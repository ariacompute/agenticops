---
type: metric
title: root_fs_used_pct（基线窗）
description: "故障前基线窗采样，每 1m 采样，单位 %"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: src-metrics/ubuntu-disk-full-baseline
    resource: metrics/ubuntu-disk-full-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-disk-full-baseline
---
# root_fs_used_pct（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 11:55 | 58 | % | 1m |
| 11:57 | 59 | % | 1m |
| 11:59 | 60 | % | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
