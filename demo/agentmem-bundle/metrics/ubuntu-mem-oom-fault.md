---
type: metric
title: MemAvailable（故障窗）
description: "2026-12-25T10:05:00Z-2026-12-25T10:19:00Z UTC，每 1m 采样，单位 MiB/2048"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: "src-mem_avail@2026-12-25T10:05Z"
    resource: "mem_avail@2026-12-25T10:05Z"
    title: "Ubuntu RCA 演练样本 mem_avail@2026-12-25T10:05Z"
graph:
  edges:
    - to: metrics/ubuntu-mem-oom-baseline
      type: derived_from
      evidence: "src-mem_avail@2026-12-25T10:05Z"
    - to: assets/ubuntu-node-03
      type: observed_in
      evidence: "src-mem_avail@2026-12-25T10:05Z"
    - to: reports/ubuntu-fault-mem-oom
      type: summarized_in
      evidence: "src-mem_avail@2026-12-25T10:05Z"
---
# MemAvailable（故障窗）

# mem_avail@2026-12-25T10:05Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 10:05 | 610 | MiB/2048 | 1m |
| 10:08 | 186 | MiB/2048 | 1m |
| 10:11 | 42 | MiB/2048 | 1m |
| 10:14 | 980 | MiB/2048 | 1m |

10:11 OOM killer 终止 pid 2210 (postgres) 后内存回落至 980 MiB
