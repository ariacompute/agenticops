---
type: alert
title: alert-ubuntu-cpu-softirq Ubuntu ksoftirqd 软中断风暴导致 CPU 饱和
description: "P2 告警，对象 ubuntu-node-02，首次时间 2026-12-25T09:02:00Z，末次时间 2026-12-25T09:20:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: src-alert-ubuntu-cpu-softirq
    resource: alert-ubuntu-cpu-softirq
    title: Ubuntu RCA 演练样本 alert-ubuntu-cpu-softirq
graph:
  edges:
    - to: assets/ubuntu-node-02
      type: affects
      evidence: src-alert-ubuntu-cpu-softirq
    - to: logs/log-ubuntu-cpu-softirq-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-cpu-softirq
    - to: logs/log-ubuntu-cpu-softirq-main
      type: evidenced_by
      evidence: src-alert-ubuntu-cpu-softirq
    - to: reports/ubuntu-fault-cpu-softirq
      type: summarized_in
      evidence: src-alert-ubuntu-cpu-softirq
---
# alert-ubuntu-cpu-softirq Ubuntu ksoftirqd 软中断风暴导致 CPU 饱和

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-cpu-softirq |
| 对象 | ubuntu-node-02 |
| 级别 | P2 |
| 首次时间 | 2026-12-25T09:02:00Z |
| 末次时间 | 2026-12-25T09:20:00Z |
| 现象 | ksoftirqd/0 CPU 接近 100%，/proc/softirqs NET_RX 单分钟增量超过 240 万 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
