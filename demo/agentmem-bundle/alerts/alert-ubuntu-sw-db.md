---
type: alert
title: alert-ubuntu-sw-db Ubuntu PostgreSQL 长事务持锁导致连接打满与慢查询
description: "P1 告警，对象 ubuntu-node-10，首次时间 2026-12-25T17:04:00Z，末次时间 2026-12-25T17:26:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T17:04:00Z"
sources:
  - id: src-alert-ubuntu-sw-db
    resource: alert-ubuntu-sw-db
    title: Ubuntu RCA 演练样本 alert-ubuntu-sw-db
graph:
  edges:
    - to: assets/ubuntu-node-10
      type: affects
      evidence: src-alert-ubuntu-sw-db
    - to: logs/log-ubuntu-sw-db-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-db
    - to: logs/log-ubuntu-sw-db-main
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-db
    - to: reports/ubuntu-fault-sw-db
      type: summarized_in
      evidence: src-alert-ubuntu-sw-db
---
# alert-ubuntu-sw-db Ubuntu PostgreSQL 长事务持锁导致连接打满与慢查询

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-sw-db |
| 对象 | ubuntu-node-10 |
| 级别 | P1 |
| 首次时间 | 2026-12-25T17:04:00Z |
| 末次时间 | 2026-12-25T17:26:00Z |
| 现象 | PG 活跃连接 200/200，慢查询占比 62%，订单写入超时 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
