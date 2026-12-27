---
type: metric
title: load1（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 load/4vcpu
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: src-metrics/ubuntu-cpu-load-baseline
    resource: metrics/ubuntu-cpu-load-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-cpu-load-baseline
---
# load1（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 08:05 | 0.40 | load/4vcpu | 1m |
| 08:07 | 0.44 | load/4vcpu | 1m |
| 08:09 | 0.42 | load/4vcpu | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
