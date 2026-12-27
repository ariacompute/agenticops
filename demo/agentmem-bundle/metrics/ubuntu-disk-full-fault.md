---
type: metric
title: root_fs_used_pct（故障窗）
description: "2026-12-25T12:01:00Z-2026-12-25T12:25:00Z UTC，每 1m 采样，单位 %"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: "src-root_used@2026-12-25T12:01Z"
    resource: "root_used@2026-12-25T12:01Z"
    title: "Ubuntu RCA 演练样本 root_used@2026-12-25T12:01Z"
graph:
  edges:
    - to: metrics/ubuntu-disk-full-baseline
      type: derived_from
      evidence: "src-root_used@2026-12-25T12:01Z"
    - to: assets/ubuntu-node-05
      type: observed_in
      evidence: "src-root_used@2026-12-25T12:01Z"
    - to: reports/ubuntu-fault-disk-full
      type: summarized_in
      evidence: "src-root_used@2026-12-25T12:01Z"
---
# root_fs_used_pct（故障窗）

# root_used@2026-12-25T12:01Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 12:01 | 86 | % | 1m |
| 12:08 | 97 | % | 1m |
| 12:12 | 100 | % | 1m |
| 12:24 | 100 | % | 1m |

同期 /var/log/nginx/access.log 由 1.2 GiB 增长至 8.6 GiB，logrotate 最近一次成功为 12 天前
