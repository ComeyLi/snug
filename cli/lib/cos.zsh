# 国内源（腾讯云 COS + CDN）：发版（release ship、mirror）和 README 媒体（ops media）共用。
#
# 桶私有，只让 CDN 读；都在 snug/ 下：
#   v<版本>/Snug-<版本>.dmg、.sha256    发过就不改，缓存一年
#   v<版本>/Snug-<版本>.pack、update.json 应用内更新：按块打的包和说明它的 update.json（Sources/SnugRelease）
#   latest/Snug.dmg                     固定的「最新版」地址（README、官网用）：发版时换成新包，不往旧版本换；
#                                       缓存 5 分钟，下载下来的文件名带版本号
#   latest/update.json                  App 启动时查它：同样只往新版本换、缓存 5 分钟
#   media/<名字>.<指纹>.<后缀>           README 的图片、视频：名字带内容指纹，内容变了地址跟着变，缓存一年
# 传文件的是 cli/tools/cos.py：每个对象带 sha256，重跑时内容一样就跳过、不一样就拒绝。
# 下载量要的 CDN 访问日志由 cli/tools/cdn_logs.py 拉（ops stats），和传文件共用密钥和 Python 环境

typeset -gr COS_VENV=$SNUG_DIR/venv
typeset -gr COS_PYTHON=$COS_VENV/bin/python
typeset -gr IMMUTABLE="public, max-age=31536000, immutable"

# 依赖照 cli/tools/cos-requirements.txt 钉死的版本装进 .snug/venv；没装好（含后来新加的依赖）就装
ensure_cos_python() {
  [[ -x $COS_PYTHON ]] && "$COS_PYTHON" -c 'import qcloud_cos, tencentcloud.cdn' 2>/dev/null && return 0
  step "准备国内源用的 Python 环境（$COS_VENV）"
  python3 -m venv "$COS_VENV"
  "$COS_PYTHON" -m pip install -q --disable-pip-version-check -r $CLI/tools/cos-requirements.txt
}

# 腾讯云密钥从哪来：环境里已经有 TENCENTCLOUD_SECRET_ID / KEY 就直接用，否则要本机配置里的加载器和凭据名
require_cloud_key() {
  [[ -n ${TENCENTCLOUD_SECRET_ID:-} && -n ${TENCENTCLOUD_SECRET_KEY:-} ]] && return 0
  [[ -n ${COS_SECRETS_LOADER:-} && -n ${COS_CREDENTIAL:-} ]] \
    || die "环境里没有腾讯云的密钥，$MACHINE_ENV 里的 COS_SECRETS_LOADER 或 COS_CREDENTIAL 也是空的"
  [[ -f $COS_SECRETS_LOADER ]] || die "找不到密钥加载器 $COS_SECRETS_LOADER"
}

# 传之前查齐：桶、地域、密钥从哪来。ship 在把关时就查，别等 GitHub 那边发完才发现传不了
require_cos_setup() {
  [[ -n ${COS_BUCKET:-} && -n ${COS_REGION:-} ]] \
    || die "没配国内源的桶：照 cli/machine.env.example 在 $MACHINE_ENV 里填 COS_BUCKET、COS_REGION"
  require_cloud_key
}

# 带着腾讯云密钥跑一个 cli/tools 下的 Python 工具。密钥只进这一个子进程：
# 用加载器时 withkey 只把密钥喂给它启动的那条命令，不留在当前 shell 里
cloud_tool() {
  local tool=$CLI/tools/$1; shift
  require_cloud_key
  ensure_cos_python
  if [[ -n ${TENCENTCLOUD_SECRET_ID:-} && -n ${TENCENTCLOUD_SECRET_KEY:-} ]]; then
    "$COS_PYTHON" -I $tool "$@"
  else
    ( source "$COS_SECRETS_LOADER"
      (( $+functions[withkey] )) || die "加载器 $COS_SECRETS_LOADER 里没有 withkey"
      withkey "$COS_CREDENTIAL" "$COS_PYTHON" -I $tool "$@" )
  fi
}

cos() {
  require_cos_setup
  cloud_tool cos.py "$@"
}

# <目录> 里的 Snug-<版本>.dmg 和 .sha256 传到国内源、从下载地址核对，再把「最新版」地址换成它
publish_cos() {
  local version=$1 dir=$2 name="Snug-$1.dmg"
  local sum; sum="$(cut -d ' ' -f 1 < "$dir/$name.sha256")"
  step "传到国内源 $DOWNLOAD_BASE/v$version/"
  cos put "$dir/$name" "$COS_PREFIX/v$version/$name" "$IMMUTABLE"
  cos put "$dir/$name.sha256" "$COS_PREFIX/v$version/$name.sha256" "$IMMUTABLE"
  verify_download "$DOWNLOAD_BASE/v$version/$name" "$sum"
  step "国内源的最新版地址"
  cos alias "$dir/$name" "$COS_PREFIX/latest/Snug.dmg" "public, max-age=300" "$version" "$name"
  # 这个地址会换内容，CDN 节点上可能还留着 5 分钟以内的旧包：上面已经回读源站核对过，这里不从 CDN 核对
  print -- "最新版地址：$DOWNLOAD_BASE/latest/Snug.dmg（CDN 节点最多 5 分钟后换上）"
}

# <目录> 里应用内更新用的 Snug-<版本>.pack 和 update.json 传到国内源、从下载地址核对，再把 latest/update.json 换成它。
# ship 和 mirror 都调；2.1.0 起的版本才有这两个文件
publish_cos_update() {
  local version=$1 dir=$2 name
  step "传应用内更新到国内源"
  for name in "Snug-$version.pack" update.json; do
    cos put "$dir/$name" "$COS_PREFIX/v$version/$name" "$IMMUTABLE"
    verify_download "$DOWNLOAD_BASE/v$version/$name" "$(shasum -a 256 "$dir/$name" | cut -d ' ' -f 1)"
  done
  cos alias "$dir/update.json" "$COS_PREFIX/latest/update.json" "public, max-age=300" "$version"
}
