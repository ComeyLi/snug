---
name: project-cli
description: 命令行 snug：snug <分组> <命令>（dev、release、ops、self）；新步骤加成分组命令、不另起脚本；生成的都在 .snug/；self link 只放软链、不改 shell 配置
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T13:29:48.085Z
---

- **形态**（11-30 定）：原来 700 多行的单文件 `scripts/snug` 拆成仓库根的 `snug <分组> <命令>`：dev（门禁、测试版、装机、远控自检、实验台）、release（dist、ship、mirror）、ops（media、stats）、self（link、unlink）。主人：「做出一套以 snug xxx xxxx 的命令行系统，而不是裸露的路径」；主人看重命令行（「在 AI 时代是一个很重要的东西」），README 的开发一节专门讲这套命令行
- **一个入口别散**（原发版规矩，范围扩到开发、运营）：新步骤加成某个分组的命令或 `cli/lib` 的部件，不另起脚本；现有分组放不下才加分组。原话：「通过一行命令行就能去出包、去 release，千万别散在各处」
- **生成的东西**一律进 `.snug/`，`.gitignore` 只留一条；SwiftPM 的 `.build/`、`footage/`、`design/prototype/assets/` 不收进来。App 运行时的数据仍在 `~/Library`（Application Support/Snug、Logs），不挪
- **装法**：`./snug` 免装即用；`snug self link` 只在 `~/.local/bin` 放软链，不装依赖、不改 shell 配置（主人想「包装起来」，按这个定的）。本机 11-30 已 link
- 用 zsh 写，不换语言。结构、加分组的步骤、模块变量要用 `typeset -g` 这些写在 docs/development.md「命令行」

**Why:** 开发、发版、运营混在一个文件里，边界在往外扩；裸路径不好记也不好写进 README。
**How to apply:** 文档、记忆、回复里写命令一律写 `snug <分组> <命令>`；改了命令行跑 `snug dev check`（含命令行自检）。发版流程见 [[project-release]]。
