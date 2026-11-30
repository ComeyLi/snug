# 端到端闭环：安卓模拟器当控制端

验证和远控有关的行为（连接判定、建屏撤屏、认屏、手势翻译），以前要人拿手机连上 Mac，一项项操作、看结果、再口述回来。现在用安卓模拟器装上远控的安卓端当控制端，开发者或 AI 自己发操作、自己读两边的信号、按时间线下结论，整个回路不用人。

2026-11-30 接连连控时，连上、断开、快速重连、选屏、会话中加屏撤屏、十几种手势都在模拟器上跑完，真手机只复核了一项（单指滑）。

工具的用法见 [实验台](../cli/lab/README.md)，这里讲怎么用它们闭环。

## 回路

```
控制端：模拟器里的远控 App              被控端：这台 Mac
  emu tap / swipe / touch ──远控的服务器──▶ 远控进程 ──注入鼠标事件──▶ 测试版 Snug ──补发手势──▶ App
  emu shot：控制端的画面                    rec：推流日志、浮窗、注入的事件     Snug.log、--dump-remote、events --pid
  emu touch：按下、移动、抬起的时刻          rec mark：记号
           └──────────────────── 同一个钟，按时刻对齐到毫秒 ────────────────────┘
```

- **驱动**：模拟器上的操作走远控自己的链路，经它的服务器连到 Mac，和真手机一样
- **观测**：分两层录。远控这一层：它列了哪些屏、推了哪块、注入了什么事件；Snug 这一层：判没判在场、建没建屏、手势翻译成了什么
- **判定**：模拟器打出的时刻、记号、两层的记录都是同一个钟，按时刻对齐，用计数说话（「按住 0.6 秒后拖：左键按下 1、拖动 43、抬起 1」），不看画面猜

## 准备（一次性）

- `snug dev lab emu setup` 装模拟器；`emu boot --window` 开窗口，`emu install <apk>` 装远控的安卓端，登录和 Mac 同一个账号。登录要人做
- 终端授权「辅助功能」或「输入监控」，`events` 才录得到注入的事件
- 记下这家远控的活动名和几个点位（连接、选屏、切输入模式在 360×800 截图里的坐标），写进 [实验台](../cli/lab/README.md#实测时的注意) 的注意事项。连连控的已经在那里

## 跑一轮

照 11-30 连连控那一轮：测试版 Snug，配置里一块手机屏。

**1. 换上测试版**。正式版先正常退出（主人在用时先问），测试版从干净的环境打开，不继承终端的环境变量：

```bash
snug dev app
pkill -TERM -f '^/Applications/Snug.app/Contents/MacOS/Snug$'
env -i HOME="$HOME" PATH=/usr/bin:/bin /usr/bin/open -n -g .snug/build/Snug.app
```

**2. 开模拟器、打开远控、开始录**：

```bash
snug dev lab emu boot                    # 无窗口，切到 adb root
snug dev lab emu open ry.asklink.mobile/org.libsdl.app.Other.SplashActivity
snug dev lab rec start e2e AskLink       # 录远控进程：推流日志、浮窗和显示器、注入的事件
```

**3. 走一步看一步**：截图，读图找下一步点哪，点，等，再截图，同时看 Snug 的日志。AI 直接读 `emu shot` 打出的缩略图。

```bash
snug dev lab emu shot e2e4               # 打印缩略图路径
snug dev lab emu tap 78 641              # 「Remote Control」
sleep 10; grep -E 'AskLink|会话|屏' ~/Library/Logs/Snug.log | tail
```

日志依次出现「检测到 AskLink 连入（overlay=否 capture=是 连上时列出=#1、#5）」「会话：开始」「「Snug 手机屏」#58 已建好」「AskLink 看不到 Snug 的屏 #58：重新连接才选得到」。和设计对得上，再走下一步。

**4. 点位摸清后，把场景串成一条命令**，时序用 `sleep` 卡住，可以反复跑。比如「建屏后 3 秒内断开再重连」：

```bash
L="snug dev lab"
$L emu tap 78 641; sleep 9               # 连上，等建屏
$L emu tap 331 771; sleep 1.5            # 齿轮
$L emu tap 180 746; sleep 2.5            # End
$L emu tap 78 641; sleep 9               # 重连
grep -E 'AskLink|会话|已建好|撤' ~/Library/Logs/Snug.log | tail -8
```

结果：会话没断，屏 #59 一直在；重连后控制端多出 Monitor2，Snug 报「看得到 Snug 的屏了」。选 Monitor2 后，`Snug --dump-remote asklink` 报「推的屏：#59」。

**5. 手势**：切到触控模式，另开一个 `events` 录 Snug 自己补发的事件（手势翻译的产出），再在模拟器上做手势：

```bash
snug dev lab events --pid "$(pgrep -f '.snug/build/Snug.app/Contents/MacOS/Snug$')" > .snug/lab/rec/e2e/snug-events.txt &
snug dev lab emu touch 1 180 620 180 300 0.5 0.6    # 按住 0.6 秒再往上拖
```

`emu touch` 打出按下、开始移动、抬起的时刻。`snug-events.txt` 里是 Snug 发出的滚动：开始 1 次、跟随 71 次、结束 1 次，接着 43 帧惯性。列表上按住再拖，成了带惯性的滚动。

**6. 收尾**：结束远程、停录、关模拟器、退出测试版、从访达重开正式版，最后确认没有留下屏：

```bash
$L rec stop e2e; $L emu stop
pkill -TERM -f '.snug/build/Snug.app/Contents/MacOS/Snug$'
osascript -e 'tell application "Finder" to open (POSIX file "/Applications/Snug.app" as alias)'
snug dev lab screens
```

## 只测远控：实验屏和手势电池

摸一家远控怎么认屏、怎么发手势，不用跑 Snug。`Snug --probe-screens` 建一块铺满校准图的实验屏，按 Ctrl-C 撤；手势做在它上面，点不到任何东西：

```bash
SNUG="$(swift build --show-bin-path)/Snug"
"$SNUG" --probe-screens 'modes=1180x820,name=手势实验屏' &           # 会话中加屏
pkill -INT -f 'name=手势实验屏'                                       # 会话中撤屏
"$SNUG" --probe-screens 'modes=1180x820,name=主屏实验屏,main=on' &   # 设成主屏，再重新连接
```

每换一种条件就重新连接，看控制端的屏幕列表（`emu shot`）和 `capture.ndjson`：`SCDisplay initWithDict:` 的 displayID 是远控列出的屏；`SCContentFilter initWithDisplay` 紧跟的那条是它要推的屏，随后 `startCaptureWithCompletionHandler:` 开推。连连控「只在连接时认屏」「每次连接从主屏开始」就是这样测出来的。

**手势电池**：每个手势前打一个记号，一次跑完一组：

```bash
t() { print "== $1"; $L rec mark g1 "$1"; shift; $L emu touch "$@"; sleep 2.5; }
t 点按      1 180 400 180 400 0 0.05
t 按0.6后拖 1 180 330 180 480 0.3 0.6
t 双指慢上  2 180 480 180 320 1.0
t 双指快上  2 180 480 180 320 0.2
```

再按记号把 `events.txt` 切段，数每段注入了什么：

```python
# python3 -I summary.py .snug/lab/rec/g1
import sys
d = sys.argv[1]
marks = [l.split(' ', 1) for l in open(f'{d}/marks.txt').read().splitlines()]
events = [l.split() for l in open(f'{d}/events.txt') if l[:2].isdigit() and len(l.split()) > 3]
for i, (start, name) in enumerate(marks):
    end = marks[i + 1][0] if i + 1 < len(marks) else '99'
    kinds = {}
    for e in events:
        if start <= e[0] < end:
            kind = e[1] + (' ' + e[3] if e[1] == 'scroll' else '')
            kinds[kind] = kinds.get(kind, 0) + 1
    print(f'{name:10}', '，'.join(f'{k} ×{n}' for k, n in kinds.items()) or '（没发）')
```

11-30 那组：

```
点按        Ldown ×1，Lup ×1
按0.6后拖   Ldown ×1，Ldrag ×43，Lup ×1
双指慢上    scroll lines=-3,0 ×23
双指快上    （没发）
```

连连控「双指快滑一格都不发」就是这样测出来的。模拟器打出的时刻和注入的事件对齐，还能量出延迟：点按抬手后约 0.19 秒才发左键。整理好的结论在 [连连控适配说明](remotes/asklink.md#输入)。

## 读什么下结论

| 想知道 | 看哪里 |
| :--- | :--- |
| 控制端看到了什么 | `emu shot` |
| Snug 判没判在场、建屏撤屏、看不看得到 Snug 的屏 | `~/Library/Logs/Snug.log` |
| 此刻的信号、推的哪块屏 | `Snug --dump-remote <远控>` |
| 远控列了哪些屏、推的哪块 | `rec` 的 `capture.ndjson` |
| 远控的浮窗出没出、电源断言 | `rec` 的 `poll.txt` |
| 远控把手势变成了什么 | `rec` 的 `events.txt` |
| Snug 把手势翻译成了什么 | `lab events --pid <Snug 的进程号>` |
| 设置有没有被误改 | `~/Library/Application Support/Snug/config.json` |

## 边界

- **否定结论用真手机复核一次**：「远控没发」这类结论可能是模拟器造成的。11-30 模拟器上单指滑什么都没发，真手机复核结果相同，才写进文档和 README
- **要人做的只剩**：首次登录远控账号、系统授权、真手机复核
- **会动真光标**：注入的是 Mac 上真实的鼠标事件，和人手上的触控板抢同一个光标。测手势前确认没人在用电脑
- **列表只在连上时刷新的远控**：每换一次条件都重新连接再看
- 其余操作上的坑（面板的关闭按钮会点穿、模拟器约占 3.5 个核）见 [实验台](../cli/lab/README.md#实测时的注意)

## 接新的远控

1. 装它的安卓端，记下活动名和几个点位
2. `rec` 录一次连接、切屏、断开：看它走不走 ScreenCaptureKit、推流日志里有什么、浮窗什么时候出
3. 用实验屏摸认屏方式：启动时、连接时，还是随时
4. 跑一组手势电池，整理成「手机上 → 发给 Mac 的」表，写进 `docs/remotes/<家>.md`
5. 适配器写好后照「跑一轮」端到端验一遍，否定结论用真手机复核
