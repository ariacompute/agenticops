---
type: log
title: queue-7 消费速率与落库成功率日志
description: 2026-12-23 09:55-10:20 UTC 下游消费观测，用于联合诊断三步取证
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-log-consumer-lag
    resource: demo/logs/consumer-lag
    title: 消息平台消费观测日志
graph:
  edges:
    - to: assets/queue-7
      type: observed_in
      evidence: src-log-consumer-lag
    - to: reports/fault-2026-12-23
      type: summarized_in
      evidence: src-log-consumer-lag
---
# queue-7 消费观测

| 时间点 (UTC) | 组件 | 队列积压 | 消费速率 | 落库成功率 |
| --- | --- | --- | --- | --- |
| 09:58 | billing-consumer | 12000 | 1200/s | 100% |
| 10:00 | billing-consumer | 11800 | 1210/s | 100% |
| 10:15 | analytics-consumer | 12100 | 1195/s | 100% |

队列积压处于历史同时段基线范围，消费速率与落库均正常，不构成升级条件。
