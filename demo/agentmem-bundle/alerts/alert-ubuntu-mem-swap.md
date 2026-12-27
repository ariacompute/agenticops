---
type: alert
title: alert-ubuntu-mem-swap Ubuntu Swap 抖动与 page allocation stalls 导致接口卡顿
description: "P2 告警，对象 ubuntu-node-04，首次时间 2026-12-25T11:03:00Z，末次时间 2026-12-25T11:22:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: src-alert-ubuntu-mem-swap
    resource: alert-ubuntu-mem-swap
    title: Ubuntu RCA 演练样本 alert-ubuntu-mem-swap
graph:
  edges:
    - to: assets/ubuntu-node-04
      type: affects
      evidence: src-alert-ubuntu-mem-swap
    - to: logs/log-ubuntu-mem-swap-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-mem-swap
    - to: logs/log-ubuntu-mem-swap-main
      type: evidenced_by
      evidence: src-alert-ubuntu-mem-swap
    - to: reports/ubuntu-fault-mem-swap
      type: summarized_in
      evidence: src-alert-ubuntu-mem-swap
---
# alert-ubuntu-mem-swap Ubuntu Swap 抖动与 page allocation stalls 导致接口卡顿

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-mem-swap |
| 对象 | ubuntu-node-04 |
| 级别 | P2 |
| 首次时间 | 2026-12-25T11:03:00Z |
| 末次时间 | 2026-12-25T11:22:00Z |
| 现象 | si/so 持续高于 40 MB/s，应用接口 P99 延迟由 80ms 升至 2400ms |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
