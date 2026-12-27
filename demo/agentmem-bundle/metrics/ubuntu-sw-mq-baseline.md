---
type: metric
title: queue_depth（基线窗）
description: 故障前基线窗采样，每 1m 采样，单位 messages
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: src-metrics/ubuntu-sw-mq-baseline
    resource: metrics/ubuntu-sw-mq-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-sw-mq-baseline
---
# queue_depth（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 17:57 | 120 | messages | 1m |
| 17:59 | 145 | messages | 1m |
| 18:01 | 132 | messages | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
