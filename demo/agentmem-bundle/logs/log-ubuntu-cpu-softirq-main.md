---
type: log
title: kernel 日志片段（支持证据）
description: "与 2026-12-25T09:02:00Z-2026-12-25T09:20:00Z UTC 故障窗重叠的 kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: src-log-ubuntu-cpu-softirq-main
    resource: log-ubuntu-cpu-softirq-main
    title: Ubuntu RCA 演练样本 log-ubuntu-cpu-softirq-main
graph:
  edges:
    - to: assets/ubuntu-node-02
      type: observed_in
      evidence: src-log-ubuntu-cpu-softirq-main
    - to: reports/ubuntu-fault-cpu-softirq
      type: summarized_in
      evidence: src-log-ubuntu-cpu-softirq-main
---
# kernel 日志片段（支持证据）

# log-ubuntu-cpu-softirq-main（支持证据）

```text
2026-12-25T09:02:11Z ubuntu-node-02 kernel: [20418.112] NETDEV WATCHDOG: eth0: transmit timeout
2026-12-25T09:05:03Z ubuntu-node-02 kernel: [20600.402] softirq: ksoftirqd/0 99.4% CPU, NET_RX backlog 128000
2026-12-25T09:05:04Z ubuntu-node-02 kernel: [20600.410] eth0: rx missed 18422 packets
```
