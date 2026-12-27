---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T16:01:00Z-2026-12-25T16:15:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: src-log-ubuntu-sys-systemd-counter
    resource: log-ubuntu-sys-systemd-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-sys-systemd-counter
graph:
  edges:
    - to: assets/ubuntu-node-09
      type: observed_in
      evidence: src-log-ubuntu-sys-systemd-counter
    - to: reports/ubuntu-fault-sys-systemd
      type: summarized_in
      evidence: src-log-ubuntu-sys-systemd-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-sys-systemd-counter（反证）

```text
2026-12-25T16:01:43Z ubuntu-node-09 kernel: [91022.001] Out of memory: Killed process: none
2026-12-25T16:01:44Z ubuntu-node-09 kernel: [91022.010] EXT4-fs error: none
2026-12-25T16:01:45Z ubuntu-node-09 systemd[1]: nginx.service: active (running)
```
