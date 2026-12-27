---
type: metric
title: swap_out（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 MB/s
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: src-metrics/ubuntu-mem-swap-baseline
    resource: metrics/ubuntu-mem-swap-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-mem-swap-baseline
---
# swap_out（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 10:58 | 0.1 | MB/s | 1m |
| 11:00 | 0.2 | MB/s | 1m |
| 11:02 | 0.1 | MB/s | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
