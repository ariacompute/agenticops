---
type: log
title: nginx 日志片段（支持证据）
description: "与 2026-12-25T19:03:00Z-2026-12-25T19:18:00Z UTC 故障窗重叠的 nginx 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T19:03:00Z"
sources:
  - id: src-log-ubuntu-sw-web-main
    resource: log-ubuntu-sw-web-main
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-web-main
graph:
  edges:
    - to: assets/ubuntu-node-12
      type: observed_in
      evidence: src-log-ubuntu-sw-web-main
    - to: reports/ubuntu-fault-sw-web
      type: summarized_in
      evidence: src-log-ubuntu-sw-web-main
---
# nginx 日志片段（支持证据）

# log-ubuntu-sw-web-main（支持证据）

```text
2026-12-25T19:07:02Z ubuntu-node-12 nginx[2110]: [error] upstream timed out (110: Connection timed out) while reading response header from upstream, client: 10.0.0.8, upstream: "http://127.0.0.1:8080/api/order"
2026-12-25T19:07:03Z ubuntu-node-12 nginx[2110]: [error] recv() failed (104: Connection reset by peer) while reading response header from upstream
2026-12-25T19:07:04Z ubuntu-node-12 app-worker[3104]: ERROR slow query 5.4s on /api/order
```
