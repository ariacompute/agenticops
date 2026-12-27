---
type: metric
title: NET_RX_softirq_per_min（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 irqs/min
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: src-metrics/ubuntu-cpu-softirq-baseline
    resource: metrics/ubuntu-cpu-softirq-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-cpu-softirq-baseline
---
# NET_RX_softirq_per_min（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 08:57 | 18200 | irqs/min | 1m |
| 08:59 | 19600 | irqs/min | 1m |
| 09:01 | 18800 | irqs/min | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
