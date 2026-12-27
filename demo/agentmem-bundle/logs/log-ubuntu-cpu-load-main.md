---
type: log
title: kernel/app 日志片段（支持证据）
description: "与 2026-12-25T08:10:00Z-2026-12-25T08:28:00Z UTC 故障窗重叠的 kernel/app 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: src-log-ubuntu-cpu-load-main
    resource: log-ubuntu-cpu-load-main
    title: Ubuntu RCA 演练样本 log-ubuntu-cpu-load-main
graph:
  edges:
    - to: assets/ubuntu-node-01
      type: observed_in
      evidence: src-log-ubuntu-cpu-load-main
    - to: reports/ubuntu-fault-cpu-load
      type: summarized_in
      evidence: src-log-ubuntu-cpu-load-main
---
# kernel/app 日志片段（支持证据）

# log-ubuntu-cpu-load-main（支持证据）

```text
2026-12-25T08:10:02Z ubuntu-node-01 kernel: [11204.310] process stress-ng (pid 4187) CPU 99.8% on CPU1
2026-12-25T08:12:19Z ubuntu-node-01 cron[912]: CRON[4182]: (ci) CMD (stress-ng --cpu 2 --cpu-load 100)
2026-12-25T08:15:00Z ubuntu-node-01 systemd[1]: Started Runaway batch calculation job.
```
