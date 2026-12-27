---
type: metric
title: inode_used_pct（故障窗）
description: "2026-12-25T13:04:00Z-2026-12-25T13:18:00Z UTC，每 1m 采样，单位 %"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: "src-inode_used@2026-12-25T13:04Z"
    resource: "inode_used@2026-12-25T13:04Z"
    title: "Ubuntu RCA 演练样本 inode_used@2026-12-25T13:04Z"
graph:
  edges:
    - to: metrics/ubuntu-disk-inode-baseline
      type: derived_from
      evidence: "src-inode_used@2026-12-25T13:04Z"
    - to: assets/ubuntu-node-06
      type: observed_in
      evidence: "src-inode_used@2026-12-25T13:04Z"
    - to: reports/ubuntu-fault-disk-inode
      type: summarized_in
      evidence: "src-inode_used@2026-12-25T13:04Z"
---
# inode_used_pct（故障窗）

# inode_used@2026-12-25T13:04Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 13:04 | 64 | % | 1m |
| 13:09 | 93 | % | 1m |
| 13:12 | 100 | % | 1m |

同期 df -h 空间使用率稳定在 44%-46%，构成关键反证
