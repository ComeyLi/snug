# snug ops：运营。README 用的图片视频传国内源、核对它们在 GitHub 上显示完整，安装包下载量
use cos

group_usage() {
  cat <<'USAGE'
snug ops：运营

  media <文件…>   把 README 用的图片、视频传到国内源，打出地址（文件名用小写字母、数字和连字符，地址里自动加内容指纹）；
                  视频只重新封装、不重新编码，去掉录制时间、地点这些元数据
  camo            README 的图在 GitHub 上空白时：经 GitHub 图片代理逐张核对内容指纹，坏的清掉它的缓存重取
  stats           安装包下载量（只读）：GitHub Release 加国内源，扣除自测；国内源的日志读 SpeakMore 的缓存
USAGE
}

# README 用的图片、视频传到国内源 media/ 下，打出地址。文件名就是地址里的名字（后面自动加内容指纹）
cmd_media() {
  (( $# )) || die "用法：snug ops media <文件…>（文件名用小写字母、数字和连字符，比如 hero-claude-code.png）"
  local tmp; tmp="$(mktemp -d)"
  local file stem ext src sum key urls=() tag=()
  for file in "$@"; do
    file="$(caller_path "$file")"
    [[ -f $file ]] || die "没有这个文件：$file"
    stem="${file:t:r}" ext="${file:e:l}"
    [[ $stem =~ '^[a-z0-9-]+$' ]] || die "文件名只用小写字母、数字和连字符：${file:t}"
    case $ext in
      png|jpg|jpeg|webp|gif) src="$file" ;;
      mp4|mov)
        # 只换封装、不重新编码：moov 挪到文件头，网页不用整个下完就能播；顺手去掉录制时间、地点这些元数据。
        # HEVC 要标成 hvc1，Safari 才肯播
        command -v ffmpeg >/dev/null || die "传视频要用 ffmpeg 重新封装，没装：brew install ffmpeg"
        tag=()
        [[ "$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of csv=p=0 "$file")" == hevc ]] && tag=(-tag:v hvc1)
        ext=mp4 src="$tmp/$stem.mp4"
        ffmpeg -v error -y -i "$file" -map 0 -c copy "${tag[@]}" -map_metadata -1 -movflags +faststart "$src" ;;
      *) die "只传图片（png、jpg、webp、gif）和视频（mp4、mov）：${file:t}" ;;
    esac
    sum="$(shasum -a 256 "$src" | cut -d ' ' -f 1)"
    key="media/$stem.${sum[1,8]}.$ext"
    cos put "$src" "$COS_PREFIX/$key" "$IMMUTABLE"
    verify_download "$DOWNLOAD_BASE/$key" "$sum"
    urls+=("$DOWNLOAD_BASE/$key")
  done
  rm -rf "$tmp"
  print -- "✅ 已在国内源："
  print -l -- "${urls[@]}"
}

# README 的图在 GitHub 上显示的是不是完整的。GitHub 的图片代理（camo）偶尔把图存成空的、截断的，
# 页面上就是一块空白：这里逐张核对，坏的清缓存重取。为什么会坏、怎么判写在 cli/tools/camo.py 开头。
# 核对的是 GitHub 上默认分支的 README（API 渲染，和页面上的 camo 地址一样；页面本身常 503）
cmd_camo() {
  local -a readmes=(${(f)"$(git grep -lF "$DOWNLOAD_BASE/media/" -- '*.md')"})
  (( ${#readmes} )) || die "仓库里没有引用国内源图片的 Markdown"
  local tmp; tmp="$(mktemp -d)"
  {
    local file
    for file in $readmes; do
      gh api -H 'Accept: application/vnd.github.html' "repos/$GH_REPO/contents/$file" > "$tmp/${file//\//_}.html" \
        || die "GitHub 渲染不了 $file（推上去了吗）"
    done
    python3 -B -I $CLI/tools/camo.py --media-base "$DOWNLOAD_BASE/media" $tmp/*.html
  } always {
    rm -rf "$tmp"
  }
}

# 安装包下载量（只读）。口径和怎么认自测写在 cli/tools/download_stats.py 开头。
# 国内源和 SpeakMore 共用 CDN 域名，访问日志由 SpeakMore 的 stats 拉取并缓存，这里只读那份缓存，不碰密钥
cmd_stats() {
  local cache=${SPEAKMORE_STATS:-}
  [[ -n $cache ]] || die "没配 SpeakMore 的统计缓存：照 cli/machine.env.example 在 $MACHINE_ENV 里填 SPEAKMORE_STATS"
  [[ -d $cache/logs ]] \
    || die "$cache/logs 不存在：先在 SpeakMore 仓库跑一次 scripts/release/with-cos-key.sh npm run stats"
  local releases; releases="$(mktemp)"
  {
    gh api --paginate "repos/$GH_REPO/releases?per_page=100" --jq '.[]' > "$releases" \
      || die "从 GitHub 取不到 Release 列表"
    python3 -B -I $CLI/tools/download_stats.py \
      --releases "$releases" --logs "$cache/logs" --self-ips "$cache/self-ips.json"
  } always {
    rm -f "$releases"
  }
}

group_main() {
  case "${1:-help}" in
    media) shift; cmd_media "$@" ;;
    camo) cmd_camo ;;
    stats) cmd_stats ;;
    help|-h|--help) group_usage ;;
    *) group_usage >&2; die "不认识的命令：snug ops $1" ;;
  esac
}
