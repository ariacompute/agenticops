---
type: log
title: systemd/dmesg 日志片段（反证）
description: "与 2026-12-25T10:05:00Z-2026-12-25T10:19:00Z UTC 故障窗重叠的 systemd/dmesg 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: src-log-ubuntu-mem-oom-counter
    resource: log-ubuntu-mem-oom-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-mem-oom-counter
graph:
  edges:
    - to: assets/ubuntu-node-03
      type: observed_in
      evidence: src-log-ubuntu-mem-oom-counter
    - to: reports/ubuntu-fault-mem-oom
      type: summarized_in
      evidence: src-log-ubuntu-mem-oom-counter
---
# systemd/dmesg 日志片段（反证）

# log-ubuntu-mem-oom-counter（反证）

```text
2026-12-25T10:11:26Z ubuntu-node-03 kernel: [31022.900] EXT4-fs error: none
2026-12-25T10:11:27Z ubuntu-node-03 kernel: [31022.910] eth0: link is up, no carrier loss
2026-12-25T10:11:28Z ubuntu-node-03 systemd[1]: nginx.service: active (running)
```
