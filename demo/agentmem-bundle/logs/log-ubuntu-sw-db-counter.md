---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T17:04:00Z-2026-12-25T17:26:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T17:04:00Z"
sources:
  - id: src-log-ubuntu-sw-db-counter
    resource: log-ubuntu-sw-db-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-db-counter
graph:
  edges:
    - to: assets/ubuntu-node-10
      type: observed_in
      evidence: src-log-ubuntu-sw-db-counter
    - to: reports/ubuntu-fault-sw-db
      type: summarized_in
      evidence: src-log-ubuntu-sw-db-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-sw-db-counter（反证）

```text
2026-12-25T17:08:05Z ubuntu-node-10 kernel: [101022.001] Out of memory: Killed process: none
2026-12-25T17:08:06Z ubuntu-node-10 kernel: [101022.010] EXT4-fs error: none
2026-12-25T17:08:07Z ubuntu-node-10 systemd[1]: postgresql.service: active (running)
```
