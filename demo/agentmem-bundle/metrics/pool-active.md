---
type: metric
title: db-primary 活跃连接数（故障窗）
description: 2026-12-23 09:55-10:20 UTC，每 1 分钟采样，单位 active/200
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-metric-pool-active
    resource: demo/metrics/pool-active
    title: 监控系统 pool_active 时序
graph:
  edges:
    - to: assets/db-primary
      type: observed_in
      evidence: src-metric-pool-active
    - to: reports/fault-2026-12-23
      type: summarized_in
      evidence: src-metric-pool-active
---
# pool_active@2026-12-23T09:58Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 09:55 | 92 | active/200 | 1m |
| 09:58 | 187 | active/200 | 1m |
| 10:00 | 200 | active/200 | 1m |
| 10:15 | 200 | active/200 | 1m |
| 10:16 | 88 | active/200 | 1m |

故障窗相对基线增长 117%，10:15 人工重启连接池后回落。
