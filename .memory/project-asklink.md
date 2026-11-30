---
name: project-asklink
description: 连连控（AskLink）适配（11-30 定接入）：只做 Mac 端；不问厂商，靠日志、行为和它的 MCP 自行闭环；半自动闭环——能自动反复跑的我全做，选屏、看画面、手势才请主人拿手机配合
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T20:00:00.000Z
---

**11-30 主人定接入**：适配层已抽好，多接一家无妨。连连控是上海控控科技有限公司的产品，英文名 AskLink；Mac 端 `/Applications/AskLink.app`（bundle `com.asklink.AskLink`，界面和 MCP 是同一个可执行文件 `AskLink`），本机 4.4.0。

**立场（主人 11-30 定）**：
- 只做 Mac 端，双方已谈妥；别再提其他平台
- 不问厂商、不找人（反馈太慢）：靠日志、行为和 MCP 自行闭环
- 按完整功能测，不讨论版本档位差异，这类事不写进任何文件
- 对外中立：README 里和其他几家并列，只陈述事实

**测试分工（半自动闭环）**：主人：「你把 98% 都给做了，我再配合你做剩下的 2%」。实际做法：连上、断开、重连、选屏、手势都用安卓模拟器跑（`snug dev lab`，方法见 docs/end-to-end.md、[[feedback-emulator-loop]]），拿日志核对；主人只在要真手机核对时上手（11-30 核对过单指滑）。往画面上点按、滑动会抢 Mac 光标，测手势前先问主人在不在用电脑。

**MCP**（11-30 用 tools/list 查的）：`AskLink --mcp`，stdio，要主程序在跑；加进 Claude Code 用 `claude mcp add --scope user --transport stdio asklink -- "/Applications/AskLink.app/Contents/MacOS/AskLink" --mcp`。能发起、断开远程桌面会话，查会话状态，列设备；另有 AI 通道（远端 shell、传文件）。不能选显示器、不能发鼠标键盘触摸、不能截画面。本机连自己连不上（见下）。

**进度（11-30）**：适配器做完、端到端验过，随 2.11.0 发布；README 三语已加连连控（图标 `remote-asklink.3cf3e6ce.png` 在国内源，camo 取回核对过），GitHub 简介、话题（asklink）已同步。11-30 跑过一轮 workflow 对抗性审查（4 个方向各 1 个 + 1 个核实者，26 条），修了：选不到的屏改按块数和顺序推算（原来集合相减会误报）、回看从一轮中途接上时块数记为不知道、日志回看合成 SystemLog、门禁也查界面名、契约补 perConnection 没人连着不报；同一次连接里停推超过 3 秒会多算块数，定为已知边界。

**主人 11-30 拍板**：
- 手势：触控模式「按住再拖」交给 DirectTouch 成跟手滚动，放弃拖动选择。单指滑真机核对过确实不发（竖屏铺满也不发），是连连控的限制不是我们的取舍
- 认屏：加 `ScreenDiscovery.perConnection`，照常连入时建屏，提示「重新连接 连连控 以识别新屏幕」，「提前准备虚拟屏」也列它。重连要在断开后 15 秒内（Snug 撤屏前），README 快速上手推荐开「提前准备」
- **「提前准备虚拟屏」不替人打开**（11-30 主人真机试过后定）：它是通用的热插拔开关，谁要谁开，装了连连控也默认关；靠设置里讲清给谁用——开关下按认屏方式写「CrossDesk、连连控 需开启；UU远程 无需」，「为什么？」里每种方式一行（2.11.0）。别再提议默认打开或另做一键常驻
- **手机上一直弹「是否允许从 Mac 粘贴」**（11-30 主人测试时遇到，重弄一下就好了）：连连控每隔几秒读 Mac 剪贴板做同步，手机端读到经通用剪贴板来的内容时 iOS 每次都问。和 Snug 无关（Snug 只在手动截图时写剪贴板）；有人报就让他在 iPhone 设置 → 连连控 →「从其他 App 粘贴」选允许。弹窗在手机上这一点是按日志推的，未经主人确认

**实测结论在 `docs/remotes/asklink.md`，工具在 `snug dev lab`（安卓模拟器当控制端，`.snug/android-sdk` 不进 git）。** 这里只记会影响决定、容易记错的：
- 推流日志和 UU 同一种（ScreenCaptureKit 进程内日志），已抽成共用的 CaptureLog/CaptureStreams/CaptureLogWatcher；连连控一路流同时带画面和声音
- 判在场：layer 3 浮窗 + 推流，推流为主；浮窗 11-30 两次（真机、模拟器）都没出，原因未查实；电源断言当控制端时也有，不能单用
- 模拟器 `emu shot`：11-30 连着 Mac 主屏时一度全黑只有光标，切到 Snug 屏后画面正常，原因未查；关控制面板点右上角 × 疑似点穿到了 Snug 屏右上角的「型号」按钮（随后弹出型号面板，没改设置），改点面板外的空白处
- **认屏只在连上那一刻**（11-30 第二次实测更正：第一次以为「切一次屏就出现」，那是撤掉的旧屏留在列表里的假象）：会话中新建的屏要重连才选得到；Monitor0 是主屏，设为主屏的 Snug 屏连上即进入
- 每次连接回到「光标」模式；触控模式下单指滑不发（本地平移），按住 0.45 秒以上再拖才发左键拖动，按住约 1 秒发右键，双指只有慢滑才发滚轮（落在光标处、一格 30 像素、无惯性）
- 不支持自连；它的日志在沙盒容器里，适配器不能读
- 第一次测时 rec 挑错了进程（MCP 桥也叫 AskLink），lab 已改成只认不带参数的那个

**How to apply:** 代码在 `Sources/Remotes/AskLink`，约定见 [[project-remote-adapter]]；连连控更新后先 `snug dev remote-check asklink`；浮窗为什么不出、比 3 秒还快的重连、退出正在看的屏后画面定格这几个边界写在 docs/remotes/asklink.md，有用户反馈时从那里接着查。界面写法见 [[feedback-remotes-interchangeable]]。
