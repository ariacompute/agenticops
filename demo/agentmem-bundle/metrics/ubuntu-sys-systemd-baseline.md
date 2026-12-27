---
type: metric
title: unit_restart_count_10m（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 restarts/10m
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: src-metrics/ubuntu-sys-systemd-baseline
    resource: metrics/ubuntu-sys-systemd-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-sys-systemd-baseline
---
# unit_restart_count_10m（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 15:55 | 0 | restarts/10m | 1m |
| 15:57 | 0 | restarts/10m | 1m |
| 15:59 | 0 | restarts/10m | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
