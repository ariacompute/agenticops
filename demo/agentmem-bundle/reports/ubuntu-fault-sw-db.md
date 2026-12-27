---
type: report
title: Ubuntu PostgreSQL 长事务持锁导致连接打满与慢查询 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T17:04:00Z"
sources:
  - id: src-reports/ubuntu-fault-sw-db
    resource: reports/ubuntu-fault-sw-db
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-sw-db
---
# Ubuntu PostgreSQL 长事务持锁导致连接打满与慢查询 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 16:59-17:03 | UTC 活跃连接基线 28-31 |
| 17:04 | UTC 迁移脚本开启长事务持有 orders 表锁 |
| 17:08 | UTC 活跃连接 200/200，出现 lock timeout 与连接槽耗尽告警 |
| 17:26 | UTC 形成待审批的会话终止与变更窗口建议 |

ai_generated: true；requires_human_confirm: true。
