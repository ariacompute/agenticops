---
type: metric
title: queue_depth（故障窗）
description: "2026-12-25T18:02:00Z-2026-12-25T18:20:00Z UTC，每 1m 采样，单位 messages"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: "src-mq_depth@2026-12-25T18:02Z"
    resource: "mq_depth@2026-12-25T18:02Z"
    title: "Ubuntu RCA 演练样本 mq_depth@2026-12-25T18:02Z"
graph:
  edges:
    - to: metrics/ubuntu-sw-mq-baseline
      type: derived_from
      evidence: "src-mq_depth@2026-12-25T18:02Z"
    - to: assets/ubuntu-node-11
      type: observed_in
      evidence: "src-mq_depth@2026-12-25T18:02Z"
    - to: reports/ubuntu-fault-sw-mq
      type: summarized_in
      evidence: "src-mq_depth@2026-12-25T18:02Z"
---
# queue_depth（故障窗）

# mq_depth@2026-12-25T18:02Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 18:02 | 18400 | messages | 1m |
| 18:08 | 296000 | messages | 1m |
| 18:15 | 480000 | messages | 1m |

同期消费者进程 CPU 0.2%，确认消费停滞而非生产能力突增
