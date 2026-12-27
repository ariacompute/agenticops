---
type: report
title: Ubuntu ksoftirqd 软中断风暴导致 CPU 饱和 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: src-reports/ubuntu-fault-cpu-softirq
    resource: reports/ubuntu-fault-cpu-softirq
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-cpu-softirq
---
# Ubuntu ksoftirqd 软中断风暴导致 CPU 饱和 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 09:02 | UTC eth0 出现 watchdog 超时，NET_RX 开始飙升 |
| 09:05 | UTC ksoftirqd/0 占满 CPU0，rx missed 持续增长 |
| 09:15 | UTC 下游 nginx 仍存活，内存与磁盘反证正常 |
| 09:20 | UTC 形成待复核的 IRQ 调优建议 |

ai_generated: true；requires_human_confirm: true。
