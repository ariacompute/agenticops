---
type: log
title: app/kernel 日志片段（支持证据）
description: "与 2026-12-25T13:04:00Z-2026-12-25T13:18:00Z UTC 故障窗重叠的 app/kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: src-log-ubuntu-disk-inode-main
    resource: log-ubuntu-disk-inode-main
    title: Ubuntu RCA 演练样本 log-ubuntu-disk-inode-main
graph:
  edges:
    - to: assets/ubuntu-node-06
      type: observed_in
      evidence: src-log-ubuntu-disk-inode-main
    - to: reports/ubuntu-fault-disk-inode
      type: summarized_in
      evidence: src-log-ubuntu-disk-inode-main
---
# app/kernel 日志片段（支持证据）

# log-ubuntu-disk-inode-main（支持证据）

```text
2026-12-25T13:12:01Z ubuntu-node-06 batch[2811]: OSError: [Errno 28] No space left on device: '/var/cache/batch/tmp-13982'
2026-12-25T13:12:02Z ubuntu-node-06 kernel: [61220.331] EXT4-fs (loop0): no free inodes, inode count 512/512
2026-12-25T13:12:03Z ubuntu-node-06 systemd[1]: tmp-cleaner.timer: last successful run 9 days ago
```
