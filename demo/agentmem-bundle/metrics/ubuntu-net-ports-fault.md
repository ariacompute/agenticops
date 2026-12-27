---
type: metric
title: tcp_timewait_count（故障窗）
description: "2026-12-25T15:02:00Z-2026-12-25T15:20:00Z UTC，每 1m 采样，单位 sockets/28232"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: "src-timewait@2026-12-25T15:02Z"
    resource: "timewait@2026-12-25T15:02Z"
    title: "Ubuntu RCA 演练样本 timewait@2026-12-25T15:02Z"
graph:
  edges:
    - to: metrics/ubuntu-net-ports-baseline
      type: derived_from
      evidence: "src-timewait@2026-12-25T15:02Z"
    - to: assets/ubuntu-node-08
      type: observed_in
      evidence: "src-timewait@2026-12-25T15:02Z"
    - to: reports/ubuntu-fault-net-ports
      type: summarized_in
      evidence: "src-timewait@2026-12-25T15:02Z"
---
# tcp_timewait_count（故障窗）

# timewait@2026-12-25T15:02Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 15:02 | 9840 | sockets/28232 | 1m |
| 15:05 | 24100 | sockets/28232 | 1m |
| 15:10 | 28200 | sockets/28232 | 1m |

故障窗可用瞬态端口接近 0，ss -tan state time-wait 计数增长 83 倍
