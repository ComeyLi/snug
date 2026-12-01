---
name: project-crossdesk
description: CrossDesk 适配（PR #58，nexmoe）：已合并、随 2.8.0 发布；已定的手势与常驻屏行为；欠 CrossDesk 一个热插拔 PR；#62 对方 11-26 已交自检材料、还没看；#69 黑边是 CrossDesk iPad 端没进全屏，已回复、已在 crossdesk#425 反馈
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T12:00:00.000Z
---

**状态**：11-24 合并（PR #58，合并提交 0f3acb3），随 2.8.0 发布。作者 nexmoe 在 Twitter 转发过 Snug，带来近 10 万浏览，是项目恩人；PR 只是初版适配，大头（读源码、重写手势层、审查、真机实测）是我们做的（致谢口径见 [[feedback-contributor-credit]]）。用户文档 `docs/remotes/crossdesk.md`。

**欠着的承诺**：kunkundi 在 kunkundi/crossdesk#200 回复「非常欢迎提交 PR」（热插拔与虚拟屏重新识别）；已在 #225 告知 Snug 已支持，并说了会按 #200 的思路提 PR。CrossDesk 显示器行为（带 v1.7.6 行号）、两轮真机录制、当时的工作清单都在已删的过程文档里：`git show a19034c:docs/remote-adapter/crossdesk/README.md`（第 3、4 节）。

**#62（待看）**：手机上一直「正在取回远程画面」，列表里两个「Snug 手机屏」，选了却推来 Mac 桌面；形状像本机 11-23 那次 CrossDesk 换格（同一格改推同一位置的另一块屏）。11-24 请对方补材料；**11-26 对方已回**：传了 `Snug-crossdesk-check.zip`（飞牛网盘链接），另附截图问「调整分辨率会自动增加屏幕吗」，还没看、没回。疑点（未验证）：`CrossDeskSlots.unreachable` 假设重建的屏会排回原来的位置，可能该提示「重启 CrossDesk」时没提示。
**#69（12-01 回复后关闭，「不计划」：Snug 不改，等 CrossDesk）**：iPad mini 7 用 CrossDesk 连有一圈黑边。量了截图：CrossDesk 画面宽高比 1.524，和 Snug 建的 914×600（1.523）一致；是 CrossDesk 的 iPad 客户端没进全屏（顶上留系统状态栏、底下留一截，画面在安全区里等比缩小，左右跟着空出 86 像素），同一块屏 UU 铺满。改比例只能去掉左右两条、UU 反倒多出上下黑边，所以不改；回复里给了只用 CrossDesk 时的变通（自定义比例 2266 × 1374）。12-01 已在 kunkundi/crossdesk#425 反馈（附测量和源码位置：v1.7.8 `RemoteSessionView.swift` 只给 iPhone 隐藏状态栏、画面越过底部安全区，iPad 不越过安全区），#69 里说了有进展再同步。
**还没看、没回的新 issue**（11-30 查）：#68 CrossDesk 下分辨率不显示 HiDPI（mingtian886，2.10.0）；#67 两块屏（手机、电脑）时 UU 和 CrossDesk 都可能拉不回远程画面（mingtian886，没给材料）。

**已定**：
- 手势必须和 UU 一样（[[feedback-gestures-core]]），前提是手机端选「绝对鼠标」；「相对鼠标」下不翻译。屏上的「手势未生效」提示手机实测出不来，主人定砍掉，README 写一句
- 「提前准备虚拟屏」只在装了「只在启动时认显示器」的远控时显示，打开前弹确认
- 常驻的屏远程中「退出」只还原窗口、屏留着（见 [[project-headless-mac]]）

**How to apply:** 改适配层守住 [[project-remote-adapter]] 的约定。CrossDesk 是 GPL，只读不拷；源码、原始调研和实验只放本机草稿区，不进仓库。
