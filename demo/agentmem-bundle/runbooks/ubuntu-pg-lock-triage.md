---
type: runbook
title: Ubuntu PostgreSQL 锁等待定界规范
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T17:04:00Z"
sources:
  - id: src-runbooks/ubuntu-pg-lock-triage
    resource: runbooks/ubuntu-pg-lock-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-pg-lock-triage
---
# Ubuntu PostgreSQL 锁等待定界规范

1. 先查 pg_stat_activity 与 pg_locks，定位持锁会话、锁级别与等待链，再核对连接数相对 max_connections 的占比。
2. 排查反证：主机 CPU/内存/磁盘 I/O 与网络链路须一并核对，禁止仅凭连接数高就归因于连接池问题。
3. 终止持锁会话与调整 max_connections 属于生产变更，须审批；输出须标注四要素与置信度。
