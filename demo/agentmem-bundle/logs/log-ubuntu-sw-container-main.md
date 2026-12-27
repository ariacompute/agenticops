---
type: log
title: containerd/kernel 日志片段（支持证据）
description: "与 2026-12-25T20:01:00Z-2026-12-25T20:16:00Z UTC 故障窗重叠的 containerd/kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T20:01:00Z"
sources:
  - id: src-log-ubuntu-sw-container-main
    resource: log-ubuntu-sw-container-main
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-container-main
graph:
  edges:
    - to: assets/ubuntu-node-13
      type: observed_in
      evidence: src-log-ubuntu-sw-container-main
    - to: reports/ubuntu-fault-sw-container
      type: summarized_in
      evidence: src-log-ubuntu-sw-container-main
---
# containerd/kernel 日志片段（支持证据）

# log-ubuntu-sw-container-main（支持证据）

```text
2026-12-25T20:04:11Z ubuntu-node-13 kernel: [132022.881] Memory cgroup out of memory: Killed process 5122 (app) total-vm:512000kB, anon-rss:248000kB
2026-12-25T20:04:12Z ubuntu-node-13 containerd[1102]: task app-worker exited: exit status 137 (OOMKilled)
2026-12-25T20:04:13Z ubuntu-node-13 kubelet[908]: Back-off restarting failed container app-worker
```
