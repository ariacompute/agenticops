---
type: log
title: rabbitmq/worker 日志片段（支持证据）
description: "与 2026-12-25T18:02:00Z-2026-12-25T18:20:00Z UTC 故障窗重叠的 rabbitmq/worker 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: src-log-ubuntu-sw-mq-main
    resource: log-ubuntu-sw-mq-main
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-mq-main
graph:
  edges:
    - to: assets/ubuntu-node-11
      type: observed_in
      evidence: src-log-ubuntu-sw-mq-main
    - to: reports/ubuntu-fault-sw-mq
      type: summarized_in
      evidence: src-log-ubuntu-sw-mq-main
---
# rabbitmq/worker 日志片段（支持证据）

# log-ubuntu-sw-mq-main（支持证据）

```text
2026-12-25T18:02:14Z ubuntu-node-11 rabbitmq-server[1402]: =WARNING REPORT==== disk free space limit 1.0 GB reached; flow control enabled
2026-12-25T18:02:15Z ubuntu-node-11 worker[3310]: ERROR heartbeat timeout to broker, connection closed
2026-12-25T18:02:16Z ubuntu-node-11 rabbitmq-server[1402]: =INFO REPORT==== queue 'orders.events' in vhost '/': messages 480000
```
