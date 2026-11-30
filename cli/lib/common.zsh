# 各分组共用：仓库常量、.snug/ 的摆法、输出、本机配置、版本号、下载核对。入口 snug 最先加载它，
# 别的部件用 use 按需加载（cli/lib/<名>.zsh，加载过的不重复加载）

typeset -gr BUNDLE_ID="com.zephyr4123.snug"
typeset -gr REPO_URL="https://github.com/zephyr4123/snug"
# gh 的 release 命令都发到这个仓库。不写明时 gh 自己从 git 远端里挑，有 upstream 就挑 upstream：
# 2.0.0 发版时它挑中了原作者的 aoyamashou/UUyc-companion，靠 --verify-tag 才没发过去
export GH_REPO="${REPO_URL#https://github.com/}"
# 国内源：桶和 SpeakMore 共用，Snug 的都在 snug/ 下，网址的路径就是桶里的对象名（摆法见 cos.zsh 开头）
typeset -gr COS_PREFIX="snug"
typeset -gr DOWNLOAD_BASE="https://dl.zephyrxiang.com/$COS_PREFIX"

# 命令行生成的东西都在 .snug/（整个不进 git）：
#   build/Snug.app      测试版（dev app、install），发版的 dist 也在这里组装
#   dist/<版本>/        可分发的安装包（release dist、ship）
#   machine.env         本机配置（样板 cli/machine.env.example）
#   venv/               国内源用的 Python 环境（传文件、拉访问日志），缺了自动装
#   stats/              国内源的 CDN 访问日志缓存和本机出口（ops stats），日志里有用户 IP
#   lab/、android-sdk/  实验台的产物和安卓 SDK（dev lab）
typeset -gr SNUG_DIR=.snug
typeset -gr APP=$SNUG_DIR/build/Snug.app
typeset -gr DIST=$SNUG_DIR/dist
typeset -gr MACHINE_ENV=$SNUG_DIR/machine.env

die() { print -u2 -- "❌ $*"; exit 1; }
warn() { print -u2 -- "⚠️  $*"; }
step() { print -- "==> $*"; }

typeset -gA _snug_loaded
use() {
  local name
  for name; do
    (( ${+_snug_loaded[$name]} )) && continue
    _snug_loaded[$name]=1
    source "$CLI/lib/$name.zsh"
  done
}

# 命令行参数里的相对路径按敲命令时所在的目录算（入口会 cd 到仓库根目录）
caller_path() { [[ $1 == /* ]] && print -r -- "$1" || print -r -- "$CALLER_DIR/$1"; }

# 本机配置：只认 KEY=VALUE 行，开头的 ~ 展开成家目录；环境里已经有的不覆盖
load_machine_env() {
  [[ -f $MACHINE_ENV ]] || return 0
  local key value
  while IFS='=' read -r key value; do
    [[ $key =~ '^[A-Z_][A-Z0-9_]*$' ]] || continue
    value="${value%\"}"; value="${value#\"}"
    [[ $value == "~/"* ]] && value="$HOME/${value#\~/}"
    [[ -n ${(P)key:-} || -z $value ]] || export "$key=$value"
  done < $MACHINE_ENV
}

read_version() {
  local version; version="$(tr -d '[:space:]' < VERSION)"
  [[ $version =~ '^[0-9]+\.[0-9]+\.[0-9]+$' ]] || die "VERSION 里的版本号不合法：「$version」"
  print -- "$version"
}

# 从下载地址拉下来比校验值：GitHub 和国内源都这样核对。
# 网络偶尔断一下（实测本机到 CDN 零星有 SSL 握手失败，curl 35）就重试，最多 3 次
verify_download() {
  local url=$1 want=$2 got
  got="$(curl -fsSL --retry 3 --retry-all-errors --retry-delay 2 "$url" | shasum -a 256 | cut -d ' ' -f 1)" || die "下载不了 $url"
  [[ $got == "$want" ]] || die "$url 上的和本机的不一样（$got ≠ $want）"
  print -- "下载地址核对过：$url"
}
