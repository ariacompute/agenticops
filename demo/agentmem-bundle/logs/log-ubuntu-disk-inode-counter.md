---
type: log
title: kernel 日志片段（反证）
description: "与 2026-12-25T13:04:00Z-2026-12-25T13:18:00Z UTC 故障窗重叠的 kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: src-log-ubuntu-disk-inode-counter
    resource: log-ubuntu-disk-inode-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-disk-inode-counter
graph:
  edges:
    - to: assets/ubuntu-node-06
      type: observed_in
      evidence: src-log-ubuntu-disk-inode-counter
    - to: reports/ubuntu-fault-disk-inode
      type: summarized_in
      evidence: src-log-ubuntu-disk-inode-counter
---
# kernel 日志片段（反证）

# log-ubuntu-disk-inode-counter（反证）

```text
2026-12-25T13:12:04Z ubuntu-node-06 kernel: [61220.400] df -h /var/cache/batch: 46% used, 272M available
2026-12-25T13:12:05Z ubuntu-node-06 kernel: [61220.410] Out of memory: Killed process: none
2026-12-25T13:12:06Z ubuntu-node-06 kernel: [61220.420] eth0: link is up
```
