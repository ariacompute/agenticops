---
type: metric
title: report_worker_rss（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 MiB/8192
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: src-metrics/ubuntu-sw-local-app-baseline
    resource: metrics/ubuntu-sw-local-app-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-sw-local-app-baseline
---
# report_worker_rss（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 20:57 | 176 | MiB/8192 | 1m |
| 20:59 | 180 | MiB/8192 | 1m |
| 21:01 | 178 | MiB/8192 | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
