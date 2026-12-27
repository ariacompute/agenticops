---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T20:01:00Z-2026-12-25T20:16:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T20:01:00Z"
sources:
  - id: src-log-ubuntu-sw-container-counter
    resource: log-ubuntu-sw-container-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-container-counter
graph:
  edges:
    - to: assets/ubuntu-node-13
      type: observed_in
      evidence: src-log-ubuntu-sw-container-counter
    - to: reports/ubuntu-fault-sw-container
      type: summarized_in
      evidence: src-log-ubuntu-sw-container-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-sw-container-counter（反证）

```text
2026-12-25T20:04:14Z ubuntu-node-13 kernel: [132022.900] node memory available 4.1 GiB, no host-level OOM
2026-12-25T20:04:15Z ubuntu-node-13 kernel: [132022.910] EXT4-fs error: none
2026-12-25T20:04:16Z ubuntu-node-13 systemd[1]: containerd.service: active (running)
```
