---
name: project-remote-adapter
description: 远控适配层：对接各家远控的部分是可替换的适配器（已接 UU、CrossDesk），核心不认识任何一家；接入指南 docs/remotes；约定、门禁、技术债
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T12:00:00.000Z
---

11-19 合入 main（2.7.3），起因是 #33、#35 问其他远控，主人：「就算咱们不做，也要留个口子给别人做」。11-23 接 CrossDesk 时补上手势整理端口 `TouchNormalizer`；11-30 接连连控（分支 `asklink-adapter`，待合并）时把「只在启动时认显示器」扩成三类认屏方式 `ScreenDiscovery`（`anytime` UU、`perConnection` 连连控、`atLaunch` CrossDesk），并把走 ScreenCaptureKit 的推流部件从 UU 抽到核心：`CaptureLog`（解析，`CaptureSource` 声明哪个进程抓、声音另走一路还是和画面同一路）、`CaptureStreams`（推流表，含每轮开头列出的屏、`CaptureSample`）、`CaptureCheck`（自检条目、信号快照读法 `signals(in:)`），系统层 `CaptureLogWatcher`、`RemoteCheckTools`（回看推流日志、进程启动时刻）。

- **文档**：接入指南 `docs/remotes/README.md`（分层、端口、步骤、几家并存、防回潮）、`docs/remotes/uu.md`、`docs/remotes/crossdesk.md`、`docs/remotes/asklink.md`；取证工具是实验台 `scripts/dev/lab`（安卓模拟器当控制端、录被控 Mac 的信号、只听不改的事件监听 `events`，用法见 `scripts/dev/README.md`；原来的 `docs/remotes/tools/crossdesk_events.swift` 11-30 并进去了，以后收进 `scripts/snug` 子命令）。当初的设计记录和三份调研 11-30 按主人要求删了（过时）：`git show a19034c:docs/remote-adapter/README.md`
- **约定**：每家两个目标 `Remote<家>`（纯逻辑，只 import Foundation、SnugCore）+ `Remote<家>System`，测试目标 `Remote<家>Tests` 在 `Tests/Remotes/<家>`；适配器类型叫 `<家>RemoteAdapter`，身份是它的静态 `identity`；只在 `Sources/Snug/App/Remotes.swift` 登记；契约驱动 `Tests/RemoteContractTests/Drivers/<家>Driver.swift`。`scripts/snug check` 先跑 `check_remote_boundaries`，漏一条就失败；名字检查按 `Sources/Remotes` 下的目录名按子串查核心、系统层、核心测试，某家的出处只能写在单独一行的注释里（`@Test` 描述里也不行），撞上无关子串加进放行表 `allowed`
- **诊断命令**：`scripts/snug remote-check <家>`、`--dump-remote` / `--check-remote`
- **契约测试的手势**：驱动的 `touchEvents` 交这家注入的原始事件；远控手机端做不到标准结果的在 `outcome` 里照实声明（连连控：长按松手是它自己发的右键、单指滑不发、按住再拖成滚动）
- **注入事件只按进程名认**（`InjectedEventSource.executableName`）：界面与服务同一个可执行文件的远控（如 RustDesk，要按 `eventSourceUserData` 认）得改核心和 `TouchEvents.swift` 的 `InjectedEvents`
- **技术债（没做）**：系统层几处判断没有测试——`CaptureLogWatcher`（现在在 SnugSystem）退避重启、`ControllerReader` 结果新鲜度、`UUAccessibility` 环检测与节点上限、`TouchTap` 分派，要先抽成纯值类型

**Why:** 社区接别家远控时，要能只看文档和契约测试就接进来，不碰核心。
**How to apply:** 改连接判定、会话、手势、资源库时守住「核心不认识任何一家远控」；某家特有的进 `Sources/Remotes/<家>`，按 UU 实测标定、各家共用的值留在共用代码并注明出处。界面写法见 [[feedback-remotes-interchangeable]]。
