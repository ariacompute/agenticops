---
type: metric
title: container_memory_usage（故障窗）
description: "2026-12-25T20:01:00Z-2026-12-25T20:16:00Z UTC，每 1m 采样，单位 MiB/256"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T20:01:00Z"
sources:
  - id: "src-cgroup_mem@2026-12-25T20:01Z"
    resource: "cgroup_mem@2026-12-25T20:01Z"
    title: "Ubuntu RCA 演练样本 cgroup_mem@2026-12-25T20:01Z"
graph:
  edges:
    - to: metrics/ubuntu-sw-container-baseline
      type: derived_from
      evidence: "src-cgroup_mem@2026-12-25T20:01Z"
    - to: assets/ubuntu-node-13
      type: observed_in
      evidence: "src-cgroup_mem@2026-12-25T20:01Z"
    - to: reports/ubuntu-fault-sw-container
      type: summarized_in
      evidence: "src-cgroup_mem@2026-12-25T20:01Z"
---
# container_memory_usage（故障窗）

# cgroup_mem@2026-12-25T20:01Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 20:01 | 198 | MiB/256 | 1m |
| 20:04 | 254 | MiB/256 | 1m |
| 20:04 | 0 (OOMKilled) | MiB/256 | 1m |
| 20:08 | 252 | MiB/256 | 1m |

容器 cgroup memory.max 命中 256 MiB 上限，oom_kill 计数由 0 增至 4
