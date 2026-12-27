---
type: log
title: systemd/app 日志片段（反证）
description: "与 2026-12-25T09:02:00Z-2026-12-25T09:20:00Z UTC 故障窗重叠的 systemd/app 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: src-log-ubuntu-cpu-softirq-counter
    resource: log-ubuntu-cpu-softirq-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-cpu-softirq-counter
graph:
  edges:
    - to: assets/ubuntu-node-02
      type: observed_in
      evidence: src-log-ubuntu-cpu-softirq-counter
    - to: reports/ubuntu-fault-cpu-softirq
      type: summarized_in
      evidence: src-log-ubuntu-cpu-softirq-counter
---
# systemd/app 日志片段（反证）

# log-ubuntu-cpu-softirq-counter（反证）

```text
2026-12-25T09:05:05Z ubuntu-node-02 systemd[1]: nginx.service: active (running)
2026-12-25T09:05:06Z ubuntu-node-02 kernel: [20600.500] Out of memory: Killed process: none
2026-12-25T09:05:07Z ubuntu-node-02 kernel: [20600.510] blk_update_request: I/O error: none
```
