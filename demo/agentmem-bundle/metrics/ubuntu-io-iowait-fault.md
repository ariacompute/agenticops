---
type: metric
title: iowait_pct（故障窗）
description: "2026-12-25T14:06:00Z-2026-12-25T14:27:00Z UTC，每 1m 采样，单位 %"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T14:06:00Z"
sources:
  - id: "src-iowait@2026-12-25T14:06Z"
    resource: "iowait@2026-12-25T14:06Z"
    title: "Ubuntu RCA 演练样本 iowait@2026-12-25T14:06Z"
graph:
  edges:
    - to: metrics/ubuntu-io-iowait-baseline
      type: derived_from
      evidence: "src-iowait@2026-12-25T14:06Z"
    - to: assets/ubuntu-node-07
      type: observed_in
      evidence: "src-iowait@2026-12-25T14:06Z"
    - to: reports/ubuntu-fault-io-iowait
      type: summarized_in
      evidence: "src-iowait@2026-12-25T14:06Z"
---
# iowait_pct（故障窗）

# iowait@2026-12-25T14:06Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 14:06 | 22.0 | % | 1m |
| 14:10 | 68.4 | % | 1m |
| 14:20 | 66.1 | % | 1m |

故障窗 await 由 1.2ms 升至 840ms，util 100%，CPU 用户态未见异常
