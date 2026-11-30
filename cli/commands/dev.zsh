# snug dev：开发。门禁、打测试版、装进「应用程序」、远控兼容自检、实验台

group_usage() {
  cat <<'USAGE'
snug dev：开发

  check                        门禁：远控适配层的边界、命令行自检，再构建全部产物、跑全部测试
  app                          打测试版 .snug/build/Snug.app 并签名：有 Developer ID 证书就用它，没有就 ad-hoc
  install                      打 App，装进「应用程序」并打开（先正常退出正在跑的 Snug，窗口会先放回原处）
  remote-check <远控> [小时]   远控兼容自检（只读）：核对 Snug 依赖这家远控的几处，回看最近几小时（默认 4）的日志；
                               名字写错时列出登记的几家
  lab <命令>                   实验台：安卓模拟器当控制端、录被控 Mac 的信号、调远控的 MCP（snug dev lab 列出命令）
USAGE
}

cmd_app() {
  use app
  resolve_identity
  build_app
  print -- "✅ $APP（$(describe_identity)）"
}

cmd_install() {
  use app
  resolve_identity
  build_app
  local target="/Applications/Snug.app"
  local pids=(${(f)"$(pgrep -f "^$target/Contents/MacOS/Snug" || true)"})
  if (( ${#pids} )); then
    # SIGTERM 走 Snug 自己的退出收尾：窗口放回原处、撤掉手机屏，再退出
    step "退出正在跑的 Snug（pid ${pids[*]}）"
    kill -TERM "${pids[@]}"
    # 最多等 20 秒：要长过 Snug 的退出收尾上限（QuitFlow.userQuitTimeout，15 秒），不然它还在放回窗口就被判成没退出
    local waited=0
    while kill -0 "${pids[@]}" 2>/dev/null; do
      (( waited < 40 )) || die "Snug 20 秒内没退出，没有替换"
      sleep 0.5; (( waited += 1 ))
    done
  fi
  step "装进 $target"
  rm -rf "$target"
  ditto "$APP" "$target"
  open "$target"
  print -- "✅ 已安装并打开 $target（$(describe_identity)）"
}

# 远控更新后先用手机照常连一次（切到 Snug 的屏），再跑这个。各家的判定在 Sources/Remotes/<家>/Logic 的 <家>Check，
# 原始材料写进 ~/Library/Logs/Snug-<名字>-check/。用调试版直接跑、不打包；辅助功能权限按终端算，没授权时只跳过读远控的界面
cmd_remote_check() {
  [[ -n ${1:-} ]] || die "要写远控的名字：snug dev remote-check <远控> [小时]"
  step "编译（debug）"
  swift build --product Snug
  "$(swift build --show-bin-path)/Snug" --check-remote "$1" ${2:+"$2"}
}

group_main() {
  case "${1:-help}" in
    check) use gate; run_gate ;;
    app) cmd_app ;;
    install) cmd_install ;;
    remote-check) cmd_remote_check "${2:-}" "${3:-}" ;;
    lab) shift; source $CLI/lab/lab.zsh; lab_main "$@" ;;
    help|-h|--help) group_usage ;;
    *) group_usage >&2; die "不认识的命令：snug dev $1" ;;
  esac
}
