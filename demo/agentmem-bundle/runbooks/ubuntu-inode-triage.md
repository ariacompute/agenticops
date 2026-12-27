---
type: runbook
title: Ubuntu inode 耗尽联合诊断条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: src-runbooks/ubuntu-inode-triage
    resource: runbooks/ubuntu-inode-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-inode-triage
---
# Ubuntu inode 耗尽联合诊断条款

1. 本体定位：同时检查 df -h 与 df -i，空间富余但 inode 100% 时优先定界为 inode 耗尽。
2. 下游校验：用 find 按目录统计文件数定位小文件来源，核对清理定时任务状态。
3. 历史比对：与基线 inode 使用率比对，排除突发大文件写入作为反证。
4. 清理小文件或重建分区属于变更，须审批；不可仅凭 ENOSPC 文案误判为空间写满。
