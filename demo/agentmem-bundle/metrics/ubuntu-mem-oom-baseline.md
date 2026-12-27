---
type: metric
title: MemAvailable（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 MiB/2048
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: src-metrics/ubuntu-mem-oom-baseline
    resource: metrics/ubuntu-mem-oom-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-mem-oom-baseline
---
# MemAvailable（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 10:00 | 1240 | MiB/2048 | 1m |
| 10:02 | 1218 | MiB/2048 | 1m |
| 10:04 | 1232 | MiB/2048 | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
