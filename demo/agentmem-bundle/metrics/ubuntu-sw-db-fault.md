---
type: metric
title: pg_stat_activity_active（故障窗）
description: "2026-12-25T17:04:00Z-2026-12-25T17:26:00Z UTC，每 1m 采样，单位 connections/200"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T17:04:00Z"
sources:
  - id: "src-pg_active@2026-12-25T17:04Z"
    resource: "pg_active@2026-12-25T17:04Z"
    title: "Ubuntu RCA 演练样本 pg_active@2026-12-25T17:04Z"
graph:
  edges:
    - to: metrics/ubuntu-sw-db-baseline
      type: derived_from
      evidence: "src-pg_active@2026-12-25T17:04Z"
    - to: assets/ubuntu-node-10
      type: observed_in
      evidence: "src-pg_active@2026-12-25T17:04Z"
    - to: reports/ubuntu-fault-sw-db
      type: summarized_in
      evidence: "src-pg_active@2026-12-25T17:04Z"
---
# pg_stat_activity_active（故障窗）

# pg_active@2026-12-25T17:04Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 17:04 | 96 | connections/200 | 1m |
| 17:08 | 200 | connections/200 | 1m |
| 17:20 | 200 | connections/200 | 1m |

故障窗 pg_locks 显示 1 个 idle in transaction 会话持有 orders 表 AccessExclusiveLock 16 分钟
