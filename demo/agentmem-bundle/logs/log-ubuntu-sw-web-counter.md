---
type: log
title: systemd/kernel 日志片段（反证）
description: "与 2026-12-25T19:03:00Z-2026-12-25T19:18:00Z UTC 故障窗重叠的 systemd/kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T19:03:00Z"
sources:
  - id: src-log-ubuntu-sw-web-counter
    resource: log-ubuntu-sw-web-counter
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-web-counter
graph:
  edges:
    - to: assets/ubuntu-node-12
      type: observed_in
      evidence: src-log-ubuntu-sw-web-counter
    - to: reports/ubuntu-fault-sw-web
      type: summarized_in
      evidence: src-log-ubuntu-sw-web-counter
---
# systemd/kernel 日志片段（反证）

# log-ubuntu-sw-web-counter（反证）

```text
2026-12-25T19:07:05Z ubuntu-node-12 systemd[1]: nginx.service: active (running)
2026-12-25T19:07:06Z ubuntu-node-12 kernel: [122022.001] Out of memory: Killed process: none
2026-12-25T19:07:07Z ubuntu-node-12 kernel: [122022.010] eth0: link is up
```
