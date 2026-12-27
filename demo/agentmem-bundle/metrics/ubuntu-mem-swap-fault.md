---
type: metric
title: swap_out（故障窗）
description: "2026-12-25T11:03:00Z-2026-12-25T11:22:00Z UTC，每 1m 采样，单位 MB/s"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: "src-swap_so@2026-12-25T11:03Z"
    resource: "swap_so@2026-12-25T11:03Z"
    title: "Ubuntu RCA 演练样本 swap_so@2026-12-25T11:03Z"
graph:
  edges:
    - to: metrics/ubuntu-mem-swap-baseline
      type: derived_from
      evidence: "src-swap_so@2026-12-25T11:03Z"
    - to: assets/ubuntu-node-04
      type: observed_in
      evidence: "src-swap_so@2026-12-25T11:03Z"
    - to: reports/ubuntu-fault-mem-swap
      type: summarized_in
      evidence: "src-swap_so@2026-12-25T11:03Z"
---
# swap_out（故障窗）

# swap_so@2026-12-25T11:03Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 11:03 | 18.4 | MB/s | 1m |
| 11:07 | 46.2 | MB/s | 1m |
| 11:15 | 44.8 | MB/s | 1m |

故障窗 Swap used 从 64 MiB 升至 1840 MiB，同时出现 page allocation stalls
