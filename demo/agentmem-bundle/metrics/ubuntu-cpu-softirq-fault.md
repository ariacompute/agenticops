---
type: metric
title: NET_RX_softirq_per_min（故障窗）
description: "2026-12-25T09:02:00Z-2026-12-25T09:20:00Z UTC，每 1m 采样，单位 irqs/min"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: "src-net_rx@2026-12-25T09:02Z"
    resource: "net_rx@2026-12-25T09:02Z"
    title: "Ubuntu RCA 演练样本 net_rx@2026-12-25T09:02Z"
graph:
  edges:
    - to: metrics/ubuntu-cpu-softirq-baseline
      type: derived_from
      evidence: "src-net_rx@2026-12-25T09:02Z"
    - to: assets/ubuntu-node-02
      type: observed_in
      evidence: "src-net_rx@2026-12-25T09:02Z"
    - to: reports/ubuntu-fault-cpu-softirq
      type: summarized_in
      evidence: "src-net_rx@2026-12-25T09:02Z"
---
# NET_RX_softirq_per_min（故障窗）

# net_rx@2026-12-25T09:02Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 09:02 | 612000 | irqs/min | 1m |
| 09:05 | 2410000 | irqs/min | 1m |
| 09:15 | 2380000 | irqs/min | 1m |

NET_RX 相对基线增长 127 倍，同时 ksoftirqd/0 占满 CPU0，用户态进程 CPU 未见异常
