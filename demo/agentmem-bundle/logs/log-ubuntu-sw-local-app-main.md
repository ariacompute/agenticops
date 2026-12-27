---
type: log
title: report-worker 日志片段（支持证据）
description: "与 2026-12-25T21:02:00Z-2026-12-25T21:25:00Z UTC 故障窗重叠的 report-worker 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: src-log-ubuntu-sw-local-app-main
    resource: log-ubuntu-sw-local-app-main
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-local-app-main
graph:
  edges:
    - to: assets/ubuntu-node-14
      type: observed_in
      evidence: src-log-ubuntu-sw-local-app-main
    - to: reports/ubuntu-fault-sw-local-app
      type: summarized_in
      evidence: src-log-ubuntu-sw-local-app-main
---
# report-worker 日志片段（支持证据）

# log-ubuntu-sw-local-app-main（支持证据）

```text
2026-12-25T21:10:04Z ubuntu-node-14 report-worker[4410]: INFO cache dict size=812400 entries, gc collected=0
2026-12-25T21:10:05Z ubuntu-node-14 report-worker[4410]: WARNING thread-7 blocked on Lock.acquire() for 300s
2026-12-25T21:10:06Z ubuntu-node-14 report-worker[4410]: ERROR task timeout, queue backlog=1840
```
