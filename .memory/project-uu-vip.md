---
name: project-uu-vip
description: UU远程 12-01 起多屏、虚拟屏纳入 VIP：README 上的对外立场、免费版不实测；接不接别家远控逐家由主人定（已接 CrossDesk，向日葵官方自做适配，11-30 定接连连控）
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-11-30T12:00:00.000Z
---

- **事实**（11-19 官方权益页）：免费版 1080p 30 帧；VIP（238 元/年）含多屏、无线副屏、虚拟屏、超级屏，2026-12-01 起生效
- **对外立场**（主人定，现行措辞以 README 顶部为准）：「致 UU远程 VIP 用户」一条（若恰为 VIP 用户，欢迎一试）+「立场」一条（独立社区项目、与 UU远程 无商业关联、不必为 Snug 专门开通；对接部分为可替换的适配层，欢迎提 PR 接入其他远控或 fork 自行适配）；致谢里有「支持商业化」一条
- **免费版行为不实测**（11-18 主人定）：不做免费账号实测，也不再提醒；对外不写，也不包装成绕开 VIP 的办法
- **别家远控逐家由主人定**：11-23 起接了 CrossDesk（2.8.0，见 [[project-crossdesk]]），向日葵官方自己做了适配版（[[project-sunlogin-port]]）。11-30 定接连连控，当天做完、合并进 main，未发版（[[project-asklink]]）。已知事实：RustDesk 11-19 实测卡在第一步（公共服务器要求控制端登录、延迟 800ms 以上，局域网直连连不进）；ToDesk、向日葵的虚拟屏只在付费档；#55（RealVNC）回复过、仍开着

**Why:** UU 收费改变了 Snug 的用户前提，措辞稍有偏差就像替 UU 推广。
**How to apply:** 提到 UU 收费照 README 现行立场写；新远控来找时把事实摆给主人，接不接由他定。
