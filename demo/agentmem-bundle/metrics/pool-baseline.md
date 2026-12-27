---
type: metric
title: db-primary 活跃连接数（基线窗）
description: 2026-12-22 同时段基线，每 1 分钟采样，单位 active/200
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-metric-pool-baseline
    resource: demo/metrics/pool-baseline
    title: 监控系统 pool_active 基线时序
graph:
  edges:
    - to: assets/db-primary
      type: observed_in
      evidence: src-metric-pool-baseline
---
# pool_active 基线窗

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 09:55 | 85 | active/200 | 1m |
| 10:00 | 91 | active/200 | 1m |
| 10:15 | 89 | active/200 | 1m |

与故障窗同口径、同采样间隔，基线均值约 88 active/200。
