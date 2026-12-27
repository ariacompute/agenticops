---
type: log
title: kernel/systemd 日志片段（反证）
description: "与 2026-12-25T21:02:00Z-2026-12-25T21:25:00Z UTC 故障窗重叠的 kernel/systemd 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: src-log-ubuntu-sw-local-app-counter
    resource: log-ubuntu-sw-local-app-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-local-app-counter
graph:
  edges:
    - to: assets/ubuntu-node-14
      type: observed_in
      evidence: src-log-ubuntu-sw-local-app-counter
    - to: reports/ubuntu-fault-sw-local-app
      type: summarized_in
      evidence: src-log-ubuntu-sw-local-app-counter
---
# kernel/systemd 日志片段（反证）

# log-ubuntu-sw-local-app-counter（反证）

```text
2026-12-25T21:10:07Z ubuntu-node-14 kernel: [141022.001] Out of memory: Killed process: none
2026-12-25T21:10:08Z ubuntu-node-14 kernel: [141022.010] EXT4-fs error: none
2026-12-25T21:10:09Z ubuntu-node-14 systemd[1]: report-worker.service: active (running)
```
