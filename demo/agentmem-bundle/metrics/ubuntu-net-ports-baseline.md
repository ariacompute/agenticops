---
type: metric
title: tcp_timewait_count（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 sockets/28232
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: src-metrics/ubuntu-net-ports-baseline
    resource: metrics/ubuntu-net-ports-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-net-ports-baseline
---
# tcp_timewait_count（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 14:57 | 320 | sockets/28232 | 1m |
| 14:59 | 355 | sockets/28232 | 1m |
| 15:01 | 340 | sockets/28232 | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
