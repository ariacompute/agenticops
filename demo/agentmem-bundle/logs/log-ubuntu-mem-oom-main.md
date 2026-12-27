---
type: log
title: kernel 日志片段（支持证据）
description: "与 2026-12-25T10:05:00Z-2026-12-25T10:19:00Z UTC 故障窗重叠的 kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: src-log-ubuntu-mem-oom-main
    resource: log-ubuntu-mem-oom-main
    title: Ubuntu RCA 演练样本 log-ubuntu-mem-oom-main
graph:
  edges:
    - to: assets/ubuntu-node-03
      type: observed_in
      evidence: src-log-ubuntu-mem-oom-main
    - to: reports/ubuntu-fault-mem-oom
      type: summarized_in
      evidence: src-log-ubuntu-mem-oom-main
---
# kernel 日志片段（支持证据）

# log-ubuntu-mem-oom-main（支持证据）

```text
2026-12-25T10:11:24Z ubuntu-node-03 kernel: [31022.881] Out of memory: Killed process 2210 (postgres) total-vm:1624184kB, anon-rss:1482100kB
2026-12-25T10:11:24Z ubuntu-node-03 kernel: [31022.882] oom-kill:constraint=CONSTRAINT_NONE,nodemask=(null),cpuset=/
2026-12-25T10:11:25Z ubuntu-node-03 systemd[1]: postgresql.service: Main process exited, code=killed, status=9/KILL
```
