---
type: metric
title: pg_stat_activity_active（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 connections/200
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T17:04:00Z"
sources:
  - id: src-metrics/ubuntu-sw-db-baseline
    resource: metrics/ubuntu-sw-db-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-sw-db-baseline
---
# pg_stat_activity_active（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 16:59 | 28 | connections/200 | 1m |
| 17:01 | 31 | connections/200 | 1m |
| 17:03 | 29 | connections/200 | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
