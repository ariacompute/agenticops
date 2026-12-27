---
type: log
title: kernel/app 日志片段（支持证据）
description: "与 2026-12-25T14:06:00Z-2026-12-25T14:27:00Z UTC 故障窗重叠的 kernel/app 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T14:06:00Z"
sources:
  - id: src-log-ubuntu-io-iowait-main
    resource: log-ubuntu-io-iowait-main
    title: Ubuntu RCA 演练样本 log-ubuntu-io-iowait-main
graph:
  edges:
    - to: assets/ubuntu-node-07
      type: observed_in
      evidence: src-log-ubuntu-io-iowait-main
    - to: reports/ubuntu-fault-io-iowait
      type: summarized_in
      evidence: src-log-ubuntu-io-iowait-main
---
# kernel/app 日志片段（支持证据）

# log-ubuntu-io-iowait-main（支持证据）

```text
2026-12-25T14:10:02Z ubuntu-node-07 kernel: [71022.112] INFO: task mysql:1840 blocked for more than 120 seconds
2026-12-25T14:10:03Z ubuntu-node-07 kernel: [71023.220] blk_update_request: I/O error: none, but queue depth 128
2026-12-25T14:10:04Z ubuntu-node-07 app[2304]: ERROR upstream timeout after 5000ms (storage wait)
```
