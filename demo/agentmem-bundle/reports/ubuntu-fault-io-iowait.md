---
type: report
title: Ubuntu 高 iowait 磁盘饱和导致业务超时 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T14:06:00Z"
sources:
  - id: src-reports/ubuntu-fault-io-iowait
    resource: reports/ubuntu-fault-io-iowait
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-io-iowait
---
# Ubuntu 高 iowait 磁盘饱和导致业务超时 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 14:01-14:05 | UTC 基线 iowait 0.3%-0.5%，await 1.2ms |
| 14:06 | UTC 批量写入任务启动，iowait 升至 22% |
| 14:10 | UTC iowait 68.4%，await 840ms，mysql 进程进入 D 状态 |
| 14:27 | UTC 形成待复核的 I/O 限流与业务隔离建议 |

ai_generated: true；requires_human_confirm: true。
