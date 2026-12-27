---
type: report
title: Ubuntu 高 load average：失控计算进程占满单核 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: src-reports/ubuntu-fault-cpu-load
    resource: reports/ubuntu-fault-cpu-load
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-cpu-load
---
# Ubuntu 高 load average：失控计算进程占满单核 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 08:05-08:09 | UTC 基线窗 load1 稳定在 0.40-0.44 |
| 08:10 | UTC cron 触发批处理任务，load1 升至 1.85 |
| 08:15 | UTC load1 达 4.80，stress-ng 占满 CPU1，内存与磁盘反证均正常 |
| 08:28 | UTC 值班台记录待审批的终止与限流方案 |

ai_generated: true；requires_human_confirm: true。
