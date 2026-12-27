---
type: runbook
title: Ubuntu I/O 等待故障报告与定界条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T14:06:00Z"
sources:
  - id: src-runbooks/ubuntu-iowait-triage
    resource: runbooks/ubuntu-iowait-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-iowait-triage
---
# Ubuntu I/O 等待故障报告与定界条款

1. 用 iostat -x 的 await/util/svctm 与 vmstat 的 wa/b 列交叉验证，确认是设备饱和而非 CPU 计算瓶颈。
2. 排查反证：内存 OOM、网络丢包与磁盘介质错误须单独核对，未复核不得定稿。
3. 报告草稿须预填待复核字段，严禁把推测写成既定事实，不得执行限流或设备更换。
