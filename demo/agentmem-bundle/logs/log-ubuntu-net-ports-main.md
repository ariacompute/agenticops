---
type: log
title: python/kernel 日志片段（支持证据）
description: "与 2026-12-25T15:02:00Z-2026-12-25T15:20:00Z UTC 故障窗重叠的 python/kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: src-log-ubuntu-net-ports-main
    resource: log-ubuntu-net-ports-main
    title: Ubuntu RCA 演练样本 log-ubuntu-net-ports-main
graph:
  edges:
    - to: assets/ubuntu-node-08
      type: observed_in
      evidence: src-log-ubuntu-net-ports-main
    - to: reports/ubuntu-fault-net-ports
      type: summarized_in
      evidence: src-log-ubuntu-net-ports-main
---
# python/kernel 日志片段（支持证据）

# log-ubuntu-net-ports-main（支持证据）

```text
2026-12-25T15:05:11Z ubuntu-node-08 gateway[4021]: OSError: [Errno 99] Cannot assign requested address
2026-12-25T15:05:12Z ubuntu-node-08 kernel: [81022.115] TCP: request_sock_TCP: Possible SYN flooding on port 443
2026-12-25T15:05:13Z ubuntu-node-08 kernel: [81023.220] nf_conntrack: table full, dropping packet
```
