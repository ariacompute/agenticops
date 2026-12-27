---
type: log
title: systemd/kernel 日志片段（反证）
description: "与 2026-12-25T14:06:00Z-2026-12-25T14:27:00Z UTC 故障窗重叠的 systemd/kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T14:06:00Z"
sources:
  - id: src-log-ubuntu-io-iowait-counter
    resource: log-ubuntu-io-iowait-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-io-iowait-counter
graph:
  edges:
    - to: assets/ubuntu-node-07
      type: observed_in
      evidence: src-log-ubuntu-io-iowait-counter
    - to: reports/ubuntu-fault-io-iowait
      type: summarized_in
      evidence: src-log-ubuntu-io-iowait-counter
---
# systemd/kernel 日志片段（反证）

# log-ubuntu-io-iowait-counter（反证）

```text
2026-12-25T14:10:05Z ubuntu-node-07 systemd[1]: nginx.service: active (running)
2026-12-25T14:10:06Z ubuntu-node-07 kernel: [71024.001] Out of memory: Killed process: none
2026-12-25T14:10:07Z ubuntu-node-07 kernel: [71024.010] eth0: no carrier loss
```
