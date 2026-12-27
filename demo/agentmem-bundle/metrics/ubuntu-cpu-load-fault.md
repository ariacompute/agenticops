---
type: metric
title: load1（故障窗）
description: "2026-12-25T08:10:00Z-2026-12-25T08:28:00Z UTC，每 1m 采样，单位 load/4vcpu"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: "src-load1@2026-12-25T08:10Z"
    resource: "load1@2026-12-25T08:10Z"
    title: "Ubuntu RCA 演练样本 load1@2026-12-25T08:10Z"
graph:
  edges:
    - to: metrics/ubuntu-cpu-load-baseline
      type: derived_from
      evidence: "src-load1@2026-12-25T08:10Z"
    - to: assets/ubuntu-node-01
      type: observed_in
      evidence: "src-load1@2026-12-25T08:10Z"
    - to: reports/ubuntu-fault-cpu-load
      type: summarized_in
      evidence: "src-load1@2026-12-25T08:10Z"
---
# load1（故障窗）

# load1@2026-12-25T08:10Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 08:10 | 1.85 | load/4vcpu | 1m |
| 08:12 | 3.60 | load/4vcpu | 1m |
| 08:15 | 4.80 | load/4vcpu | 1m |
| 08:25 | 4.72 | load/4vcpu | 1m |

故障窗相对基线增长约 1043%，同时 ps 显示单个 stress-ng 进程持续占用 100% CPU
