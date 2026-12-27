---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T12:01:00Z-2026-12-25T12:25:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: src-log-ubuntu-disk-full-counter
    resource: log-ubuntu-disk-full-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-disk-full-counter
graph:
  edges:
    - to: assets/ubuntu-node-05
      type: observed_in
      evidence: src-log-ubuntu-disk-full-counter
    - to: reports/ubuntu-fault-disk-full
      type: summarized_in
      evidence: src-log-ubuntu-disk-full-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-disk-full-counter（反证）

```text
2026-12-25T12:12:07Z ubuntu-node-05 kernel: [52011.500] Out of memory: Killed process: none
2026-12-25T12:12:08Z ubuntu-node-05 kernel: [52011.510] eth0: link is up, no carrier loss
2026-12-25T12:12:09Z ubuntu-node-05 systemd[1]: ssh.service: active (running)
```
