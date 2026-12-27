---
type: report
title: Ubuntu Swap 抖动与 page allocation stalls 导致接口卡顿 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: src-reports/ubuntu-fault-mem-swap
    resource: reports/ubuntu-fault-mem-swap
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-mem-swap
---
# Ubuntu Swap 抖动与 page allocation stalls 导致接口卡顿 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 11:00-11:02 | UTC 基线 si/so 接近 0，Swap used 64 MiB |
| 11:03 | UTC 工作集增长，开始持续换出 |
| 11:07 | UTC si/so 达 46 MB/s，出现 1842ms page allocation stall |
| 11:22 | UTC 值班台记录待审批的限流与内存评估项 |

ai_generated: true；requires_human_confirm: true。
