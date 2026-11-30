---
name: feedback-memory-hygiene
description: 拍板被推翻时当场改掉原记忆（不只在新记忆里写「推翻了」）；发版、关 issue 后把「待做」「等对方」改成结果；过时的记忆和文档一律清掉；拿记忆当依据前先对 README、git 现状
metadata:
  node_type: memory
  type: feedback
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T12:00:00.000Z
---

11-30 主人问连连控，我拿 project-uu-vip 里 11-19 的「专注 UU、暂不接其他远控」提醒他得改主意。那条 11-23 就被 CrossDesk 推翻、README 也早改了，只是推翻写在了 project-crossdesk 里，原记忆和索引没改。主人：「11 月 19 号拍的版早废弃了呀……如果有文档和记忆过时了，就全都清除掉」。

**Why:** 过时的记忆会被当成现行决定引用，比没有记忆更误事；主人不想再为旧结论纠正一次。

**How to apply:**
- 新决定推翻旧决定时，同一次改动里把旧记忆改成现行结论（不留删除线和「⚠️更正」的旧文），索引行一起改
- 发版、关 issue、合 PR、对方回复后，把记忆里对应的「待做」「等对方」「进行中」改成结果
- 过时的过程文档、设计记录直接删，记忆里留一行 `git show <提交>:<路径>` 即可（11-30 删了 docs/remote-adapter）
- 拿记忆里的决定当依据前，先对一眼 README、git log、issue 状态
