---
type: log
title: nginx/kernel 日志片段（支持证据）
description: "与 2026-12-25T12:01:00Z-2026-12-25T12:25:00Z UTC 故障窗重叠的 nginx/kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: src-log-ubuntu-disk-full-main
    resource: log-ubuntu-disk-full-main
    title: Ubuntu RCA 演练样本 log-ubuntu-disk-full-main
graph:
  edges:
    - to: assets/ubuntu-node-05
      type: observed_in
      evidence: src-log-ubuntu-disk-full-main
    - to: reports/ubuntu-fault-disk-full
      type: summarized_in
      evidence: src-log-ubuntu-disk-full-main
---
# nginx/kernel 日志片段（支持证据）

# log-ubuntu-disk-full-main（支持证据）

```text
2026-12-25T12:12:04Z ubuntu-node-05 nginx[1204]: [crit] open() "/var/log/nginx/access.log" failed (28: No space left on device)
2026-12-25T12:12:05Z ubuntu-node-05 kernel: [52011.420] EXT4-fs (sda1): warning: free inodes count below threshold is not met
2026-12-25T12:12:06Z ubuntu-node-05 systemd[1]: logrotate.service: last successful run 12 days ago
```
