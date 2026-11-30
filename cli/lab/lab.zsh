# snug dev lab：适配远控用的实验台（雏形）。拿安卓模拟器当控制端、录被控 Mac 这边的信号、调远控的 MCP。
# 用法和探测到的结论见 cli/lab/README.md。产物在 .snug/lab，安卓 SDK 在 .snug/android-sdk（都不进 git）。
# 小工具（tools/ 下）按需编译：源文件比可执行文件新才重编

# 用绝对路径：rec 里的后台循环、pkill 的匹配串都带着它们
typeset -gr LAB=$PWD/$SNUG_DIR/lab
typeset -gr LAB_TOOLS=$PWD/$CLI/lab/tools
typeset -gr SDK=$PWD/$SNUG_DIR/android-sdk
typeset -gr AVD=snug-controller
typeset -gr AVD_IMAGE="system-images;android-35;google_apis;arm64-v8a"
typeset -gr CMDLINE_TOOLS=https://dl.google.com/android/repository/commandlinetools-mac-15641748_latest.zip

lab_usage() {
  cat <<'USAGE'
snug dev lab：实验台（用法和各家远控探测到的结论见 cli/lab/README.md）

  emu setup                    下载命令行工具、模拟器、Android 15 arm64 镜像，建 AVD snug-controller（一次性）
  emu boot [--window] | stop   开机（默认无窗口，切到 adb root）/ 关机
  emu shot <名>                截图，打印缩略图路径
  emu tap|long|swipe|key …     单指点按、长按、滑动、按键（坐标用 360×800 截图里的）
  emu touch <手指数> …         多点触控、按住后再移动
  emu install <apk>            装远控的安卓包
  emu open <包名/活动>         打开 App
  rec start <名> <进程名>      录被控 Mac 这边：推流日志、电源断言 / 窗口 / 显示器、注入的鼠标事件
  rec mark <名> <文字>         打时间戳记号，事后对时间线
  rec stop <名>                停止录制，列出录到的文件
  events …、screens …          单独录注入的鼠标事件、列显示器和窗口
  mcp <工具> ['{参数}'] …      在同一个桥进程里按顺序调远控的 MCP（默认连连控，LAB_MCP 换命令）
USAGE
}

android_env() {
  # java_home -v 17+ 找不到合适的版本时会退回别的 JDK、照样返回成功，所以按 java -version 实际的主版本号判
  local jh=${JAVA_HOME:-$(/usr/libexec/java_home 2>/dev/null)} major
  major=$("$jh/bin/java" -version 2>&1 | sed -nE '1s/.*version "([0-9]+).*/\1/p')
  (( ${major:-0} >= 17 )) || die "要 Java 17 以上（brew install --cask temurin），现在是：${major:-没有}"
  export JAVA_HOME=$jh
  # SDK、AVD、adb 的用户目录都放在项目里，不碰 ~/.android
  export ANDROID_HOME=$SDK ANDROID_SDK_ROOT=$SDK ANDROID_USER_HOME=$SDK/user ANDROID_AVD_HOME=$SDK/user/avd ANDROID_EMULATOR_HOME=$SDK/user
  export PATH=$SDK/cmdline-tools/latest/bin:$SDK/platform-tools:$SDK/emulator:$PATH
}

tool() {
  local name=$1; shift
  local bin=$LAB/bin/$name src=$LAB_TOOLS/$name.swift
  mkdir -p $LAB/bin
  [[ -x $bin && $bin -nt $src ]] || swiftc -O $src -o $bin
  $bin "$@"
}

# 模拟器坐标一律用 360×800 截图里的，×3 即 1080×2400
px() { print $(( $1 * 3 )); }

lab_emu() {
  android_env
  local sub=${1:-}; shift || true
  case $sub in
    setup)
      mkdir -p $SDK/user/avd && touch $SDK/.metadata_never_index
      if [[ ! -x $SDK/cmdline-tools/latest/bin/sdkmanager ]]; then
        curl -sSL --retry 3 -o $SDK/cmdline.zip $CMDLINE_TOOLS
        rm -rf $SDK/cmdline-tools && mkdir -p $SDK/cmdline-tools && unzip -q $SDK/cmdline.zip -d $SDK/cmdline-tools
        mv $SDK/cmdline-tools/cmdline-tools $SDK/cmdline-tools/latest && rm $SDK/cmdline.zip
      fi
      yes | sdkmanager --licenses >/dev/null
      sdkmanager --install platform-tools emulator "$AVD_IMAGE"
      if [[ ! -d $ANDROID_AVD_HOME/$AVD.avd ]]; then
        print no | avdmanager create avd -n $AVD -k "$AVD_IMAGE" -d pixel_7
        # 默认不收电脑键盘，登录时打不了字
        sed -i '' 's/^hw.keyboard *=.*/hw.keyboard = yes/' $ANDROID_AVD_HOME/$AVD.avd/config.ini
      fi
      print "✅ 模拟器就绪：snug dev lab emu boot" ;;
    boot)
      # --window：要人在模拟器里操作（登录）时开窗口；平时不开，少占 WindowServer
      local window=(-no-window); [[ ${1:-} == --window ]] && window=()
      mkdir -p $LAB
      nohup emulator -avd $AVD $window -no-audio -no-boot-anim -gpu host -no-snapshot-save > $LAB/emulator.log 2>&1 &
      adb wait-for-device
      until [[ $(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r') == 1 ]]; do sleep 1; done
      # root 才能写 /dev/input 注入多点触控
      adb root >/dev/null && sleep 2 && adb wait-for-device
      print "✅ 模拟器已开机（$( [[ -z $window ]] && print 有窗口 || print 无窗口 )）" ;;
    stop) adb emu kill >/dev/null 2>&1 || true; print "已关" ;;
    shot)
      local name=${1:?用法：snug dev lab emu shot <名>}; mkdir -p $LAB/shots
      adb exec-out screencap -p > $LAB/shots/$name.png
      sips -Z 800 $LAB/shots/$name.png --out $LAB/shots/${name}s.png >/dev/null
      print $LAB/shots/${name}s.png ;;
    tap) adb shell input tap $(px $1) $(px $2) ;;
    swipe) adb shell input swipe $(px $1) $(px $2) $(px $3) $(px $4) ${5:-300} ;;
    long) adb shell input swipe $(px $1) $(px $2) $(px $1) $(px $2) ${3:-1200} ;;
    key) adb shell input keyevent $1 ;;
    touch)
      # 多点触控：touch <手指数> x1 y1 x2 y2 <秒> [按住秒数]，各指横向错开 60，约 60 帧每秒
      mkdir -p $LAB
      python3 -I $LAB_TOOLS/touch.py "$@" > $LAB/touch.sh
      adb push $LAB/touch.sh /data/local/tmp/lab-touch.sh >/dev/null 2>&1
      adb shell sh /data/local/tmp/lab-touch.sh ;;
    install) adb install -r -g "$(caller_path "${1:?用法：snug dev lab emu install <apk>}")" ;;
    open) adb shell am start -W -n ${1:?用法：snug dev lab emu open <包名/活动>} >/dev/null ;;
    *) die "snug dev lab emu setup|boot [--window]|stop|shot|tap|swipe|long|key|touch|install|open" ;;
  esac
}

# 录被控 Mac 这边：远控进程里 ScreenCaptureKit 的几类日志（ndjson）、每 0.5 秒的电源断言 / 它的窗口 / 显示器、它注入的鼠标事件
lab_rec() {
  local sub=${1:-} name=${2:?用法：snug dev lab rec start <名> <进程可执行文件名> / rec stop <名>}
  local dir=$LAB/rec/$name
  case $sub in
    start)
      local exe=${3:?要给进程的可执行文件名，比如 AskLink}
      # 只认不带参数启动的那个：同名的还有带参数的辅助进程（比如连连控的 MCP 桥 AskLink --mcp）
      local pid=$(ps -axo pid=,args= | awk -v exe="/$exe" '{ if (NF == 2 && substr($2, length($2) - length(exe) + 1) == exe) { print $1; exit } }')
      [[ -n $pid ]] || die "$exe 没在运行"
      rm -rf $dir && mkdir -p $dir && print $pid > $dir/pid && touch $dir/run
      local key terms=()
      # 前四类和正式解析的 CaptureLogParser.keywords（SnugCore/Remote/CaptureLog.swift）一致，另多录建过滤器、建流两类
      for key in "SCDisplay initWithDict:" "CaptureWithCompletionHandler:]" "addStreamOutput:type:" "SCStream dealloc]" "SCContentFilter initWith" "SCStream initWithFilter"; do
        terms+=("eventMessage CONTAINS \"$key\"")
      done
      local predicate="processID == $pid AND (${(j: OR :)terms})"
      nohup /usr/bin/log stream --style ndjson --level debug --predicate "$predicate" > $dir/capture.ndjson 2>&1 &
      tool events --pid $pid 3600 > $dir/events.txt 2>&1 &
      tool screens >/dev/null  # 先编好，下面的循环里不重编
      nohup zsh -c "while [[ -f $dir/run ]]; do print \"=== \$(date +%H:%M:%S)\"; pmset -g assertions | grep -i $exe; $LAB/bin/screens windows $pid; $LAB/bin/screens; sleep 0.5; done" > $dir/poll.txt 2>&1 &
      print "录制中：$dir（$exe $pid）" ;;
    stop)
      [[ -d $dir ]] || die "没有 $dir"
      rm -f $dir/run
      pkill -f "predicate processID == $(<$dir/pid) AND" || true
      pkill -f "$LAB/bin/events --pid $(<$dir/pid)" || true
      wc -l $dir/* ;;
    mark) zmodload zsh/datetime; print "$(strftime %H:%M:%S $EPOCHSECONDS).${${EPOCHREALTIME#*.}[1,3]} ${*:3}" >> $dir/marks.txt ;;
    *) die "snug dev lab rec start|stop|mark <名> …" ;;
  esac
}

lab_main() {
  case "${1:-help}" in
    emu) shift; lab_emu "$@" ;;
    rec) shift; lab_rec "$@" ;;
    events) shift; tool events "$@" ;;
    screens) shift; tool screens "$@" ;;
    mcp) shift; python3 -I $LAB_TOOLS/mcp.py "$@" ;;
    help|-h|--help) lab_usage ;;
    *) lab_usage >&2; die "不认识的命令：snug dev lab $1" ;;
  esac
}
