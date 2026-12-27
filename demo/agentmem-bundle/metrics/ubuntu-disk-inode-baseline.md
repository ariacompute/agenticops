---
type: metric
title: inode_used_pct（基线窗）
description: "故障前基线窗采样，每 1m 采样，单位 %"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: src-metrics/ubuntu-disk-inode-baseline
    resource: metrics/ubuntu-disk-inode-baseline
    title: Ubuntu RCA 演练样本 metrics/ubuntu-disk-inode-baseline
---
# inode_used_pct（基线窗）

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 12:59 | 18 | % | 1m |
| 13:01 | 20 | % | 1m |
| 13:03 | 22 | % | 1m |

基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。
