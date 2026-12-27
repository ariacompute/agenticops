---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T11:03:00Z-2026-12-25T11:22:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: src-log-ubuntu-mem-swap-counter
    resource: log-ubuntu-mem-swap-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-mem-swap-counter
graph:
  edges:
    - to: assets/ubuntu-node-04
      type: observed_in
      evidence: src-log-ubuntu-mem-swap-counter
    - to: reports/ubuntu-fault-mem-swap
      type: summarized_in
      evidence: src-log-ubuntu-mem-swap-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-mem-swap-counter（反证）

```text
2026-12-25T11:07:34Z ubuntu-node-04 kernel: [41204.001] Out of memory: Killed process: none
2026-12-25T11:07:35Z ubuntu-node-04 kernel: [41204.010] EXT4-fs error: none
2026-12-25T11:07:36Z ubuntu-node-04 systemd[1]: app.service: active (running)
```
