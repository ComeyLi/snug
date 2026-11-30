---
name: project-asklink
description: 连连控（AskLink）适配（11-30 定接入）：只做 Mac 端；不问厂商，靠日志、行为和它的 MCP 自行闭环；半自动闭环——能自动反复跑的我全做，选屏、看画面、手势才请主人拿手机配合
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T18:40:00.000Z
---

**11-30 主人定接入**：适配层已抽好，多接一家无妨。连连控是上海控控科技有限公司的产品，英文名 AskLink；Mac 端 `/Applications/AskLink.app`（bundle `com.asklink.AskLink`，界面和 MCP 是同一个可执行文件 `AskLink`），本机 4.4.0。

**立场（主人 11-30 定）**：
- 只做 Mac 端，双方已谈妥；别再提其他平台
- 不问厂商、不找人（反馈太慢）：靠日志、行为和 MCP 自行闭环
- 按完整功能测，不讨论版本档位差异，这类事不写进任何文件
- 对外中立：README 里和其他几家并列，只陈述事实

**测试分工（半自动闭环）**：能全自动、反复跑的（连上、断开、重连，对应连接判定、建屏撤屏、断开时序，最容易出错）由我用 MCP 反复跑、拿日志核对；MCP 做不了的（选屏、看画面、手势）才请主人拿手机做简单操作，手势录一次做成回放夹具。主人：「你把 98% 都给做了，我再配合你做剩下的 2%」。

**MCP**（11-30 用 tools/list 查的）：`AskLink --mcp`，stdio，要主程序在跑；加进 Claude Code 用 `claude mcp add --scope user --transport stdio asklink -- "/Applications/AskLink.app/Contents/MacOS/AskLink" --mcp`。能发起、断开远程桌面会话，查会话状态，列设备；另有 AI 通道（远端 shell、传文件）。不能选显示器、不能发鼠标键盘触摸、不能截画面。本机连自己连不上（见下）。

**实测结论在 `docs/remotes/asklink.md`，工具在 `scripts/dev/lab`（安卓模拟器当控制端，`.android-sdk` 不进 git）。** 这里只记会影响决定、容易记错的：
- 推流日志和 UU 同一种（ScreenCaptureKit 进程内日志），已抽成共用的 CaptureLog/CaptureStreams/CaptureLogWatcher；连连控一路流同时带画面和声音
- 判在场：layer 3 浮窗 + 推流；电源断言当控制端时也有，不能单用
- **认屏只在连上那一刻**（11-30 第二次实测更正：第一次以为「切一次屏就出现」，那是撤掉的旧屏留在列表里的假象）：会话中新建的屏要重连才选得到；Monitor0 是主屏，设为主屏的 Snug 屏连上即进入
- 每次连接回到「光标」模式；触控模式下单指滑不发（本地平移），按住 0.45 秒以上再拖才发左键拖动，按住约 1 秒发右键，双指只有慢滑才发滚轮（落在光标处、一格 30 像素、无惯性）
- 不支持自连；它的日志在沙盒容器里，适配器不能读
- 第一次测时 rec 挑错了进程（MCP 桥也叫 AskLink），lab 已改成只认不带参数的那个

**How to apply:** 照 [[project-remote-adapter]] 的约定加 `RemoteAskLink`、`RemoteAskLinkSystem`；手势照 [[feedback-gestures-core]] 做到和 UU 一样；接 CrossDesk 的经验见 [[project-crossdesk]]；界面写法见 [[feedback-remotes-interchangeable]]。
