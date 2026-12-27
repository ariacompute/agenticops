---
type: report
title: Ubuntu 内存耗尽触发 OOM killer 杀掉数据库进程 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: src-reports/ubuntu-fault-mem-oom
    resource: reports/ubuntu-fault-mem-oom
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-mem-oom
---
# Ubuntu 内存耗尽触发 OOM killer 杀掉数据库进程 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 10:00-10:04 | UTC 基线 MemAvailable 1218-1240 MiB |
| 10:05 | UTC 内存开始快速下降，与批处理作业启动时间一致 |
| 10:11 | UTC 内核触发 OOM killer 终止 postgres (anon-rss 1.48 GiB) |
| 10:14 | UTC 内存回落，下游 order-service 出现 503，待人工恢复 |

ai_generated: true；requires_human_confirm: true。
