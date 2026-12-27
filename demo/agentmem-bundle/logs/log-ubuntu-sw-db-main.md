---
type: log
title: postgresql 日志片段（支持证据）
description: "与 2026-12-25T17:04:00Z-2026-12-25T17:26:00Z UTC 故障窗重叠的 postgresql 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T17:04:00Z"
sources:
  - id: src-log-ubuntu-sw-db-main
    resource: log-ubuntu-sw-db-main
    title: Ubuntu RCA 演练样本 log-ubuntu-sw-db-main
graph:
  edges:
    - to: assets/ubuntu-node-10
      type: observed_in
      evidence: src-log-ubuntu-sw-db-main
    - to: reports/ubuntu-fault-sw-db
      type: summarized_in
      evidence: src-log-ubuntu-sw-db-main
---
# postgresql 日志片段（支持证据）

# log-ubuntu-sw-db-main（支持证据）

```text
2026-12-25T17:08:02Z ubuntu-node-10 postgres[1840]: [2210] ERROR: canceling statement due to lock timeout
2026-12-25T17:08:03Z ubuntu-node-10 postgres[1840]: [2211] DETAIL: Process holding the lock: 2901; wait event: Lock
2026-12-25T17:08:04Z ubuntu-node-10 postgres[1840]: [2212] WARNING: remaining connection slots are reserved for non-replication superuser connections
```
