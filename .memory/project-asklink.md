---
name: project-asklink
description: 连连控（AskLink）适配（11-30 定接入）：只做 Mac 端；不问厂商，靠日志、行为和它的 MCP 自行闭环；半自动闭环——能自动反复跑的我全做，选屏、看画面、手势才请主人拿手机配合
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T12:30:00.000Z
---

**11-30 主人定接入**：适配层已抽好，多接一家无妨。连连控是上海控控科技有限公司的产品，英文名 AskLink；Mac 端 `/Applications/AskLink.app`（bundle `com.asklink.AskLink`，界面和 MCP 是同一个可执行文件 `AskLink`），本机 4.4.0。

**立场（主人 11-30 定）**：
- 只做 Mac 端，双方已谈妥；别再提其他平台
- 不问厂商、不找人（反馈太慢）：靠日志、行为和 MCP 自行闭环
- 按完整功能测，不讨论版本档位差异，这类事不写进任何文件
- 对外中立：README 里和其他几家并列，只陈述事实

**测试分工（半自动闭环）**：能全自动、反复跑的（连上、断开、重连，对应连接判定、建屏撤屏、断开时序，最容易出错）由我用 MCP 反复跑、拿日志核对；MCP 做不了的（选屏、看画面、手势）才请主人拿手机做简单操作，手势录一次做成回放夹具。主人：「你把 98% 都给做了，我再配合你做剩下的 2%」。

**MCP**（11-30 用 tools/list 查的）：`AskLink --mcp`，stdio，要主程序在跑；加进 Claude Code 用 `claude mcp add --scope user --transport stdio asklink -- "/Applications/AskLink.app/Contents/MacOS/AskLink" --mcp`。能发起、断开远程桌面会话，查会话状态，列设备；另有 AI 通道（远端 shell、传文件）。不能选显示器、不能发鼠标键盘触摸、不能截画面。本机连自己连不上（见下）。

**本机实测（11-30，手机连 Mac 一次、切屏 4 次）**：
- 不支持自连：本机用 MCP 连自己，40 秒后 `failed / connection_failed`（权限全开后重试一样）
- 连上（00:55:24）：AskLink 持有电源断言「AskLink using SDL_DisableScreenSaver」（NoDisplaySleepAssertion），同时出现一个 layer 3、标题「连连控」的浮窗（270×108，6 秒后缩成 36×36）；断开（00:56:24）两样同时消失。注意：本机当控制端时也持有这条断言（自连那次），判在场不能只看它
- 推哪块屏：走 ScreenCaptureKit，replayd 的系统日志里 `SLContentStream createStreamWithSession … displayID = 0x00000005, size = 3840x2160` 直接给出屏号；先推主屏，切屏是先停旧流、约 0.7 秒后开新流；断开时停流
- 认屏是动态的：外接显示器在 AskLink 启动后才接上，手机照样选得到、推得出（不像 CrossDesk 只在启动时认屏）
- 注入：WindowServer 记了 AskLink 进程的 IOHID 事件（UserIsActive 断言），注入事件来自 `AskLink` 这个可执行文件
- 它的日志在沙盒容器 `~/Library/Containers/com.asklink.AskLink/Data/AskLink/logs/`，受「其他 App 数据」保护，终端读不到；适配器不能靠它（会给用户弹授权框）
- 自动化的控制端改用安卓模拟器 + 官网安卓包（adb 点按、滑动、截图），待主人点头再装

**How to apply:** 照 [[project-remote-adapter]] 的约定加 `RemoteAskLink`、`RemoteAskLinkSystem`；手势照 [[feedback-gestures-core]] 做到和 UU 一样；接 CrossDesk 的经验见 [[project-crossdesk]]；界面写法见 [[feedback-remotes-interchangeable]]。
