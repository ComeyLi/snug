---
name: project-iphone-duo
description: "iPhone Duo 内屏按原生比例建屏（PR #73、issue #72）：12-01 随 2.11.1 发布、#72 已回复；真机 UU 画面待作者验证，结果回来再定别的折叠屏"
metadata:
  node_type: memory
  type: project
  originSessionId: f97709de-705a-489b-bb7a-7353b1fba51c
  modified: 2026-12-01T11:37:48.727Z
---

12-01 合并 Nexmoe 的 PR #73（合并提交 b65cbf5），当天随 2.11.1 热修复发布：机型库条目可标 `usesNativeAspectRatio`，标了的手机屏横竖都不扣 UU 工具栏；iPhone Duo 内屏横置最清晰一档 2670×1878，外屏照常扣。依据是 #72 作者（Duo 重度用户，也是 PR 作者）实测电脑模式 2670×1878 能铺满；修复版在 Duo 上的 UU 画面作者还没验证。

主人的态度：机型比例大多按厂商参数加推测定的，九成以上没实测过；懂行的重度用户给的修复，看一眼没问题就合。

**发版后**：#72 随 PR 合并自动关了，发版后按 [[feedback-issue-replies]] 补了回复，请作者用 UU 实测是否铺满。作者验证结果回来后，再定要不要推广到别的折叠屏内屏（安卓折叠屏内屏现在仍按扣完工具栏、夹成方屏处理，见 ScreenFitTests、ScreenResolutionTests）。

相关：[[project-resolution]]、[[project-phone-screen]]
