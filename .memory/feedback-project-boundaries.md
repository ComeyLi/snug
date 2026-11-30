---
name: feedback-project-boundaries
description: 项目之间边界要清晰：Snug 不依赖 SpeakMore 等别的项目的脚本、缓存、配置；要复用就复制一份归 Snug 自己
metadata:
  node_type: memory
  type: feedback
  originSessionId: 7f892b78-140c-4108-82e1-9328bf9d8137
  modified: 2026-11-30T15:00:22.800Z
---

Snug 不调用、不读取别的项目（尤其 SpeakMore）的脚本、缓存、配置。要复用那边的东西，就复制一份进 Snug，两份内容可以一样，但各归各的项目。

主人原话（11-30）：「不要什么东西都从那取。边界思维是很重要的，边界一定要清晰，不然你这两个项目粘在一起不好」「如果需要复用，你就直接 copy 一份过来」。

另外，把命令收进命令行，取数要轻：不要为了一行命令出数而每次大量下载、留一堆缓存垃圾。只有第一次重、以后增量很小的做法可以接受。

**Why:** 11-30 把下载量收进 `snug ops stats` 时，原来要先到 SpeakMore 仓库跑它的 stats、再读它的缓存，两个项目粘在一起。第一版改成每次重下 30 天日志，被主人叫停（「太蠢了」）；包一层去调 SpeakMore 的 stats 也被叫停。最后定为 Snug 自己用自己的密钥增量同步。
**How to apply:** 新做的功能要用到别的项目的东西时，复制进来，不要跨仓库调用或读路径。两个项目共用的是云上的设施（同一个 COS 桶、CDN 域名 dl.zephyrxiang.com、本机密钥库里的同一份凭据），这些不算依赖；但关于它们的知识要在 Snug 自己的记忆和文档里记全。见 [[project-domestic-mirror]]、[[project-cli]]。
