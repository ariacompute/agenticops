---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T18:02:00Z-2026-12-25T18:20:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: src-log-ubuntu-sw-mq-counter
    resource: log-ubuntu-sw-mq-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-mq-counter
graph:
  edges:
    - to: assets/ubuntu-node-11
      type: observed_in
      evidence: src-log-ubuntu-sw-mq-counter
    - to: reports/ubuntu-fault-sw-mq
      type: summarized_in
      evidence: src-log-ubuntu-sw-mq-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-sw-mq-counter（反证）

```text
2026-12-25T18:02:17Z ubuntu-node-11 kernel: [112022.001] Out of memory: Killed process: none
2026-12-25T18:02:18Z ubuntu-node-11 kernel: [112022.010] eth0: link is up, rx dropped 0
2026-12-25T18:02:19Z ubuntu-node-11 systemd[1]: rabbitmq-server.service: active (running)
```
