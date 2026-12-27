---
type: runbook
title: Ubuntu OOM 定界与处置规范
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: src-runbooks/ubuntu-oom-triage
    resource: runbooks/ubuntu-oom-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-oom-triage
---
# Ubuntu OOM 定界与处置规范

1. 以内核 oom-kill 记录为直接证据，核对 total-vm/anon-rss 与 MemAvailable 同窗曲线，并确认被终止进程身份。
2. 排查反证：磁盘 I/O 错误、网络中断与服务单元其他失败原因不得被误判为 OOM 后果。
3. 禁止仅凭相关性下根因结论；须区分内存泄漏、突发负载或 cgroup 限额触发。
4. 恢复数据库与调整内存限额属于生产变更，须值班审批；报告发布由人工完成。
