# snug release：发版。打可分发的包、发到 GitHub 和国内源、给已公开的版本补传国内源。
#
# 约定（照 SpeakMore 的 ship）：
# - 两个下载地址：GitHub Release，和国内源（腾讯云 COS + CDN，国内下载快，官网也从这里取）
# - 发过的版本不改：GitHub 上这个版本已经公开、包又和本机的不一样，就拒绝；国内源同名的包内容不一样也拒绝。要改就升版本号
# - 断了别重打：.snug/dist/<版本>/ 里留着打好的包和它出自哪个提交，ship 重跑时直接用，只补没做完的那一步
use sign app gate cos

group_usage() {
  cat <<'USAGE'
snug release：发版

  dist            打可分发的安装包 .snug/dist/<版本>/Snug-<版本>.dmg：Developer ID 签名，App 和 dmg 各自公证、钉票据；
                  再把公证过的 App 打成应用内更新用的 Snug-<版本>.pack
  ship            发版：把关 → check → dist → 写 update.json（更新日志取自标签说明）→ GitHub Release 草稿、传包 →
                  公开 → 传国内源 → 两边都从下载地址核对
  mirror <版本>   把 GitHub 上已经公开的版本补传到国内源：snug release mirror 2.0.0

发版：改好 VERSION 并提交，打带说明的同名标签推上去，再 ship（Release 的说明取自标签说明）：
  git tag -a v2.0.0 -m "…" && git push origin v2.0.0
  snug release ship
USAGE
}

# 交给苹果公证并等结果。没拿到结论（连不上、超时）隔 30 秒重交，最多 3 次；
# 苹果给了不通过的结论就不重交，把问题清单打出来
notarize() {
  local file=$1 out id="" verdict="" attempt
  for attempt in 1 2 3; do
    out="$(xcrun notarytool submit "$file" --keychain-profile "$MAC_NOTARY_PROFILE" --wait --output-format json || true)"
    id="$(print -r -- "$out" | plutil -extract id raw -o - - 2>/dev/null || true)"
    verdict="$(print -r -- "$out" | plutil -extract status raw -o - - 2>/dev/null || true)"
    [[ -n $id && -n $verdict ]] && break
    (( attempt < 3 )) || die "交给苹果公证 3 次都没拿到结果：${file:t}"
    warn "公证没拿到结果（第 $attempt 次，共 3 次），30 秒后重交"
    sleep 30
  done
  if [[ $verdict == "Accepted" ]]; then
    print -- "公证通过：${file:t}（$id）"
    return 0
  fi
  xcrun notarytool log "$id" --keychain-profile "$MAC_NOTARY_PROFILE" >&2 || true
  die "${file:t} 没过公证：$verdict（编号 $id）"
}

require_distribution_setup() {
  (( DEVELOPER_ID )) || die "可分发的包要用 Developer ID Application 证书签名，钥匙串里没有（或 MAC_SIGNING_IDENTITY 指的不是）"
  [[ -n ${MAC_NOTARY_PROFILE:-} ]] || die "没配公证档案。先把 App Store Connect 的 API key 存进钥匙串，再把档案名写进 $MACHINE_ENV：
    xcrun notarytool store-credentials <档案名> --key AuthKey_<Key ID>.p8 --key-id <Key ID> --issuer <Issuer ID>
    echo 'MAC_NOTARY_PROFILE=<档案名>' >> $MACHINE_ENV"
}

# 公证要读钥匙串里的档案；屏幕锁上后档案读不出来，公证中途会失败。打包期间不让机器睡、不让屏幕锁
keep_awake() { caffeinate -d -i -w $$ & }

# App 装进 dmg：打开后左边是 Snug，右边是「应用程序」的替身，拖过去就装好
make_dmg() {
  local dmg=$1 stage; stage="$(mktemp -d)"
  ditto "$APP" "$stage/Snug.app"
  ln -s /Applications "$stage/Applications"
  # ULMO（LZMA）比默认的 UDZO 小，macOS 10.15 起都打得开
  hdiutil create -quiet -volname Snug -srcfolder "$stage" -format ULMO -ov "$dmg"
  rm -rf "$stage"
}

# 发版工具（Sources/SnugRelease）：打更新包、写 update.json
release_tool() { swift run -c release --quiet snug-release "$@"; }

# 打可分发的包，产物在 .snug/dist/<版本>/：dmg、它的 .sha256、BUILT_FROM（出自哪个提交；工作区有改动时带 -dirty，ship 不会用）
cmd_dist() {
  resolve_identity
  require_distribution_setup
  keep_awake
  local version; version="$(read_version)"
  local out="$DIST/$version" dmg="$DIST/$version/Snug-$version.dmg"
  local commit; commit="$(git rev-parse HEAD)"
  [[ -z "$(git status --porcelain)" ]] || { commit="$commit-dirty"; warn "工作区有没提交的改动：这个包只能自己用，ship 不会用它"; }
  rm -rf "$out"
  mkdir -p "$out"

  build_app
  verify_distribution_signature "$APP"
  step "公证 App"
  local zip="$out/Snug-$version-notarize.zip"
  ditto -c -k --keepParent "$APP" "$zip"
  notarize "$zip"
  rm -f "$zip"
  xcrun stapler staple -q "$APP"
  xcrun stapler validate -q "$APP"
  spctl --assess --type execute "$APP" || die "Gatekeeper 不认 $APP"

  step "应用内更新包"
  release_tool pack "$APP" "$version" "$out"

  step "打 dmg"
  make_dmg "$dmg"
  sign "$dmg"
  verify_distribution_signature "$dmg"
  step "公证 dmg"
  notarize "$dmg"
  xcrun stapler staple -q "$dmg"
  xcrun stapler validate -q "$dmg"
  # 双击打开 dmg 时系统做的就是这一项检查
  spctl --assess --type open --context context:primary-signature "$dmg" || die "Gatekeeper 不认 $dmg"

  (cd "$out" && shasum -a 256 "${dmg:t}" > "${dmg:t}.sha256")
  print -- "$commit" > "$out/BUILT_FROM"
  print -- "✅ $dmg（$(describe_identity)，已公证）"
}

# 本地的包能不能直接拿去发：出自 HEAD、工作区当时干净、校验值对得上
dist_is_current() {
  local version=$1 out="$DIST/$1"
  [[ -f $out/BUILT_FROM && -f $out/Snug-$version.dmg && -f $out/Snug-$version.dmg.sha256 ]] || return 1
  [[ -f $out/Snug-$version.pack && -f $out/update-package.json ]] || return 1
  [[ "$(cat "$out/BUILT_FROM")" == "$(git rev-parse HEAD)" ]] || return 1
  (cd "$out" && shasum -a 256 -c -s "Snug-$version.dmg.sha256")
}

check_github_account() {
  command -v gh >/dev/null || die "没装 gh（GitHub 命令行）"
  local login; login="$(gh api user --jq .login 2>/dev/null)" || die "gh 没登录（或 GH_CONFIG_DIR 指的配置目录里没有登录）"
  if [[ -n ${GITHUB_ACCOUNT:-} && $login != "$GITHUB_ACCOUNT" ]]; then
    die "gh 现在是 $login，发版要用 $GITHUB_ACCOUNT：在 $MACHINE_ENV 里把 GH_CONFIG_DIR 指向只登录了 $GITHUB_ACCOUNT 的配置目录"
  fi
}

cmd_ship() {
  local version; version="$(read_version)"
  local tag="v$version" dmg_name="Snug-$version.dmg"

  step "把关"
  [[ -z "$(git status --porcelain)" ]] || die "工作区有没提交的改动：发出去的会和标签对不上"
  # grep 不用 -q：提前退出会让前面的 git 吃 SIGPIPE，pipefail 下误判成失败
  git tag --points-at HEAD | grep -x "$tag" >/dev/null || die "HEAD 上没有标签 $tag（VERSION 里是 $version）"
  [[ "$(git cat-file -t "$tag")" == "tag" ]] || die "$tag 是轻量标签：Release 的说明取自标签说明，请用 git tag -a 重打"
  local remote; remote="$(git ls-remote origin "refs/tags/$tag^{}" | cut -f 1)"
  [[ $remote == "$(git rev-parse HEAD)" ]] || die "标签 $tag 还没推到 GitHub，或者那边指的不是这个提交"
  check_github_account
  require_cos_setup

  # 已经公开的版本不改；草稿可以接着传
  local state=""
  state="$(gh release view "$tag" --json isDraft --jq 'if .isDraft then "draft" else "published" end' 2>/dev/null || true)"

  local out="$DIST/$version"
  if dist_is_current "$version"; then
    step "$out 里的包出自这个提交，直接用"
  else
    [[ $state != "published" ]] || die "$tag 已经公开，本机却没有出自这个提交的包：发过的版本不能改，要改就升版本号"
    run_gate
    cmd_dist
  fi
  local dmg="$out/$dmg_name"
  step "update.json"
  release_tool feed "$version" "$out"
  local assets=("$dmg" "$dmg.sha256" "$out/Snug-$version.pack" "$out/update.json")

  case $state in
    published)
      step "$tag 已经公开，只核对下载地址" ;;
    draft)
      step "接着传到已有的草稿 $tag"
      gh release upload "$tag" "${assets[@]}" --clobber ;;
    *)
      step "建 GitHub Release 草稿 $tag"
      gh release create "$tag" "${assets[@]}" --draft --verify-tag --notes-from-tag --title "Snug $version" ;;
  esac
  if [[ $state != "published" ]]; then
    step "公开 $tag"
    gh release edit "$tag" --draft=false --latest
  fi

  step "从 GitHub 的下载地址核对"
  local asset
  for asset in "${assets[@]:#*.sha256}"; do
    verify_download "$REPO_URL/releases/download/$tag/${asset:t}" "$(shasum -a 256 "$asset" | cut -d ' ' -f 1)"
  done

  publish_cos "$version" "$out"
  publish_cos_update "$version" "$out"
  print -- "✅ Snug $version 已发布：$REPO_URL/releases/tag/$tag · 国内源 $DOWNLOAD_BASE/v$version/$dmg_name"
}

# 把 GitHub 上已经公开的版本补传到国内源：包从 GitHub 下载、比过校验值再传，两边是同一个文件
cmd_mirror() {
  local version="${1#v}"
  [[ $version =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || die "用法：snug release mirror <版本>，比如 snug release mirror 2.0.0"
  local tag="v$version" name="Snug-$version.dmg"
  check_github_account
  require_cos_setup
  [[ "$(gh release view "$tag" --json isDraft --jq .isDraft 2>/dev/null)" == "false" ]] \
    || die "GitHub 上没有已经公开的 $tag：国内源只补传公开了的版本，新版本用 snug release ship 发"
  local dir; dir="$(mktemp -d)"
  step "从 GitHub 下载 $tag 的安装包"
  gh release download "$tag" --pattern "$name" --pattern "$name.sha256" --dir "$dir"
  (cd "$dir" && shasum -a 256 -c -s "$name.sha256") || die "下载下来的 $name 和 GitHub 上的校验值对不上"
  publish_cos "$version" "$dir"
  # 有应用内更新的版本一并补传，latest/update.json 才会跟着换。grep 不用 -q，理由同 cmd_ship
  if gh release view "$tag" --json assets --jq '.assets[].name' | grep -x update.json >/dev/null; then
    gh release download "$tag" --pattern "Snug-$version.pack" --pattern update.json --dir "$dir"
    publish_cos_update "$version" "$dir"
  fi
  rm -rf "$dir"
  print -- "✅ Snug $version 已在国内源：$DOWNLOAD_BASE/v$version/$name"
}

group_main() {
  case "${1:-help}" in
    dist) cmd_dist ;;
    ship) cmd_ship ;;
    mirror) cmd_mirror "${2:-}" ;;
    help|-h|--help) group_usage ;;
    *) group_usage >&2; die "不认识的命令：snug release $1" ;;
  esac
}
