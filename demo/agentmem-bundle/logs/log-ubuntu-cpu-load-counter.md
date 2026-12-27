---
type: log
title: systemd/dmesg 日志片段（反证）
description: "与 2026-12-25T08:10:00Z-2026-12-25T08:28:00Z UTC 故障窗重叠的 systemd/dmesg 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: src-log-ubuntu-cpu-load-counter
    resource: log-ubuntu-cpu-load-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-cpu-load-counter
graph:
  edges:
    - to: assets/ubuntu-node-01
      type: observed_in
      evidence: src-log-ubuntu-cpu-load-counter
    - to: reports/ubuntu-fault-cpu-load
      type: summarized_in
      evidence: src-log-ubuntu-cpu-load-counter
---
# systemd/dmesg 日志片段（反证）

# log-ubuntu-cpu-load-counter（反证）

```text
2026-12-25T08:15:01Z ubuntu-node-01 systemd[1]: nginx.service: active (running), no unit failures
2026-12-25T08:15:02Z ubuntu-node-01 kernel: [11204.912] Out of memory: Killed process: none
2026-12-25T08:15:03Z ubuntu-node-01 kernel: [11204.920] EXT4-fs error: none
```
