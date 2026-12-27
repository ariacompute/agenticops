---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T15:02:00Z-2026-12-25T15:20:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: src-log-ubuntu-net-ports-counter
    resource: log-ubuntu-net-ports-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-net-ports-counter
graph:
  edges:
    - to: assets/ubuntu-node-08
      type: observed_in
      evidence: src-log-ubuntu-net-ports-counter
    - to: reports/ubuntu-fault-net-ports
      type: summarized_in
      evidence: src-log-ubuntu-net-ports-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-net-ports-counter（反证）

```text
2026-12-25T15:05:14Z ubuntu-node-08 kernel: [81024.001] eth0: link is up, no carrier loss, rx dropped 0
2026-12-25T15:05:15Z ubuntu-node-08 kernel: [81024.010] Out of memory: Killed process: none
2026-12-25T15:05:16Z ubuntu-node-08 systemd[1]: nginx.service: active (running)
```
