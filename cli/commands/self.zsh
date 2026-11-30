# snug self：命令行自己。在 ~/.local/bin 放一个指向本仓库入口的软链，任何目录都能直接敲 snug；
# 不装依赖、不改 shell 配置，去掉就是删这一个软链。不覆盖别人放在那里的 snug

typeset -gr LINK_DIR=$HOME/.local/bin
typeset -gr LINK=$LINK_DIR/snug
# 入口已经 cd 到仓库根目录，$PWD 是真实路径
typeset -gr ENTRY=$PWD/snug

group_usage() {
  cat <<'USAGE'
snug self：命令行自己

  link     在 ~/.local/bin 放一个指向这个仓库的 snug，任何目录都能直接敲 snug（不装依赖、不改 shell 配置）
  unlink   去掉它
USAGE
}

is_ours() { [[ -L $LINK && ${LINK:A} == ${ENTRY:A} ]]; }

cmd_link() {
  if is_ours; then
    print -- "已经装好：$LINK → $ENTRY"
  else
    [[ ! -e $LINK && ! -L $LINK ]] || die "$LINK 已经有了（$(readlink "$LINK" 2>/dev/null || print 不是软链)），没有覆盖：确认是什么、删掉后再装"
    mkdir -p "$LINK_DIR"
    ln -s "$ENTRY" "$LINK"
    print -- "✅ 已装：$LINK → $ENTRY"
  fi
  # 这里只提示，不替人改 shell 配置。先 rehash：whence 查的命令表可能还没有刚放的软链
  rehash
  if (( ! ${path[(Ie)$LINK_DIR]} )); then
    warn "$LINK_DIR 不在 PATH 里：在 shell 配置里加一行 export PATH=\"\$HOME/.local/bin:\$PATH\"，重开终端"
  elif [[ "$(whence -p snug)" != "$LINK" ]]; then
    warn "PATH 里排在前面的 snug 是 $(whence -p snug)，敲 snug 用的是它"
  fi
}

cmd_unlink() {
  if is_ours; then
    rm "$LINK"
    print -- "✅ 已去掉 $LINK"
  elif [[ -e $LINK || -L $LINK ]]; then
    die "$LINK 不是指向这个仓库的 snug（$(readlink "$LINK" 2>/dev/null || print 不是软链)），没有删"
  else
    print -- "没装过：$LINK 不存在"
  fi
}

group_main() {
  case "${1:-help}" in
    link) cmd_link ;;
    unlink) cmd_unlink ;;
    help|-h|--help) group_usage ;;
    *) group_usage >&2; die "不认识的命令：snug self $1" ;;
  esac
}
