---
type: runbook
title: Ubuntu 容器 OOMKilled 定界规范
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T20:01:00Z"
sources:
  - id: src-runbooks/ubuntu-container-oom-triage
    resource: runbooks/ubuntu-container-oom-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-container-oom-triage
---
# Ubuntu 容器 OOMKilled 定界规范

1. 区分 cgroup 限额触发的 OOMKilled 与宿主机全局 OOM，核对 memory.max/memory.events 与退出码 137。
2. 排查反证：宿主机空闲内存、节点内核日志与磁盘错误须核对，禁止把容器限额误判为宿主机内存不足。
3. 调整容器内存限额或发布版本属于变更，须审批；输出须含四要素与置信度。
