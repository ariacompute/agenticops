---
type: alert
title: alert-ubuntu-sw-mq Ubuntu 消息队列积压与磁盘告警（消费者停滞）
description: "P2 告警，对象 ubuntu-node-11，首次时间 2026-12-25T18:02:00Z，末次时间 2026-12-25T18:20:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: src-alert-ubuntu-sw-mq
    resource: alert-ubuntu-sw-mq
    title: Ubuntu RCA 演练样本 alert-ubuntu-sw-mq
graph:
  edges:
    - to: assets/ubuntu-node-11
      type: affects
      evidence: src-alert-ubuntu-sw-mq
    - to: logs/log-ubuntu-sw-mq-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-mq
    - to: logs/log-ubuntu-sw-mq-main
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-mq
    - to: reports/ubuntu-fault-sw-mq
      type: summarized_in
      evidence: src-alert-ubuntu-sw-mq
---
# alert-ubuntu-sw-mq Ubuntu 消息队列积压与磁盘告警（消费者停滞）

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-sw-mq |
| 对象 | ubuntu-node-11 |
| 级别 | P2 |
| 首次时间 | 2026-12-25T18:02:00Z |
| 末次时间 | 2026-12-25T18:20:00Z |
| 现象 | 队列 orders.events 积压 48 万条，MQ 数据盘使用率 91%，消费者心跳超时 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
