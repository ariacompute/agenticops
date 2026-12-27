---
type: runbook
title: Ubuntu 磁盘空间故障处置规范
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: src-runbooks/ubuntu-disk-triage
    resource: runbooks/ubuntu-disk-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-disk-triage
---
# Ubuntu 磁盘空间故障处置规范

1. 先以 df -h 与 du -x 分层定位增长目录，再结合 logrotate 状态与 nginx/kernel 的 ENOSPC 日志确认根因。
2. 须用 df -i 排查 inode 耗尽作为反证，并核对内存与网络日志，禁止仅凭使用率 100% 就归因于日志。
3. 清理日志与触发 logrotate 属于生产变更，须审批；不得在定界阶段删除业务数据。
