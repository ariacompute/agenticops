---
type: metric
title: report_worker_rss（故障窗）
description: "2026-12-25T21:02:00Z-2026-12-25T21:25:00Z UTC，每 1m 采样，单位 MiB/8192"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: "src-rss@2026-12-25T21:02Z"
    resource: "rss@2026-12-25T21:02Z"
    title: "Ubuntu RCA 演练样本 rss@2026-12-25T21:02Z"
graph:
  edges:
    - to: metrics/ubuntu-sw-local-app-baseline
      type: derived_from
      evidence: "src-rss@2026-12-25T21:02Z"
    - to: assets/ubuntu-node-14
      type: observed_in
      evidence: "src-rss@2026-12-25T21:02Z"
    - to: reports/ubuntu-fault-sw-local-app
      type: summarized_in
      evidence: "src-rss@2026-12-25T21:02Z"
---
# report_worker_rss（故障窗）

# rss@2026-12-25T21:02Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 21:02 | 410 | MiB/8192 | 1m |
| 21:10 | 1120 | MiB/8192 | 1m |
| 21:20 | 1640 | MiB/8192 | 1m |

RSS 单调增长且任务完成速率由 120/min 降至 0/min，主机仍有 6.2 GiB 可用内存
