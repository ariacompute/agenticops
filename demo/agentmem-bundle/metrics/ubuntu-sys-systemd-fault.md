---
type: metric
title: unit_restart_count_10m（故障窗）
description: "2026-12-25T16:01:00Z-2026-12-25T16:15:00Z UTC，每 1m 采样，单位 restarts/10m"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: "src-restarts@2026-12-25T16:01Z"
    resource: "restarts@2026-12-25T16:01Z"
    title: "Ubuntu RCA 演练样本 restarts@2026-12-25T16:01Z"
graph:
  edges:
    - to: metrics/ubuntu-sys-systemd-baseline
      type: derived_from
      evidence: "src-restarts@2026-12-25T16:01Z"
    - to: assets/ubuntu-node-09
      type: observed_in
      evidence: "src-restarts@2026-12-25T16:01Z"
    - to: reports/ubuntu-fault-sys-systemd
      type: summarized_in
      evidence: "src-restarts@2026-12-25T16:01Z"
---
# unit_restart_count_10m（故障窗）

# restarts@2026-12-25T16:01Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 16:01 | 5 | restarts/10m | 1m |
| 16:05 | 5 | restarts/10m | 1m |
| 16:14 | 5 | restarts/10m | 1m |

16:01:42 UTC 后 unit 处于 failed，ActiveEnterTimestamp 不再推进
