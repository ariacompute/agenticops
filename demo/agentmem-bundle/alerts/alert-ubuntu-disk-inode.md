---
type: alert
title: alert-ubuntu-disk-inode Ubuntu inode 耗尽而磁盘空间尚余
description: "P2 告警，对象 ubuntu-node-06，首次时间 2026-12-25T13:04:00Z，末次时间 2026-12-25T13:18:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: src-alert-ubuntu-disk-inode
    resource: alert-ubuntu-disk-inode
    title: Ubuntu RCA 演练样本 alert-ubuntu-disk-inode
graph:
  edges:
    - to: assets/ubuntu-node-06
      type: affects
      evidence: src-alert-ubuntu-disk-inode
    - to: logs/log-ubuntu-disk-inode-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-disk-inode
    - to: logs/log-ubuntu-disk-inode-main
      type: evidenced_by
      evidence: src-alert-ubuntu-disk-inode
    - to: reports/ubuntu-fault-disk-inode
      type: summarized_in
      evidence: src-alert-ubuntu-disk-inode
---
# alert-ubuntu-disk-inode Ubuntu inode 耗尽而磁盘空间尚余

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-disk-inode |
| 对象 | ubuntu-node-06 |
| 级别 | P2 |
| 首次时间 | 2026-12-25T13:04:00Z |
| 末次时间 | 2026-12-25T13:18:00Z |
| 现象 | 应用创建临时文件报 No space left on device，但 df -h 显示使用率仅 46% |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
