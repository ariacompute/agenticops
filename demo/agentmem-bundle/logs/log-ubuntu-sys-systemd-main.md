---
type: log
title: systemd/orders-api 日志片段（支持证据）
description: "与 2026-12-25T16:01:00Z-2026-12-25T16:15:00Z UTC 故障窗重叠的 systemd/orders-api 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: src-log-ubuntu-sys-systemd-main
    resource: log-ubuntu-sys-systemd-main
    title: Ubuntu RCA 演练样本 log-ubuntu-sys-systemd-main
graph:
  edges:
    - to: assets/ubuntu-node-09
      type: observed_in
      evidence: src-log-ubuntu-sys-systemd-main
    - to: reports/ubuntu-fault-sys-systemd
      type: summarized_in
      evidence: src-log-ubuntu-sys-systemd-main
---
# systemd/orders-api 日志片段（支持证据）

# log-ubuntu-sys-systemd-main（支持证据）

```text
2026-12-25T16:01:11Z ubuntu-node-09 systemd[1]: orders-api.service: Main process exited, code=exited, status=1/FAILURE
2026-12-25T16:01:21Z ubuntu-node-09 orders-api[1204]: ERROR failed to bind 0.0.0.0:8080: Address already in use
2026-12-25T16:01:42Z ubuntu-node-09 systemd[1]: orders-api.service: Failed with result 'start-limit-hit'.
```
