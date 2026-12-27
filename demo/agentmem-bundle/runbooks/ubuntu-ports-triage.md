---
type: runbook
title: Ubuntu 端口耗尽定界规范
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: src-runbooks/ubuntu-ports-triage
    resource: runbooks/ubuntu-ports-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-ports-triage
---
# Ubuntu 端口耗尽定界规范

1. 用 ss -tan 按状态聚合 TIME_WAIT/ESTABLISHED，核对 ip_local_port_range 与 nf_conntrack 上限。
2. 排查反证：网卡丢包、链路中断、内存耗尽与 CPU 打满不得被误判为端口耗尽。
3. 禁止仅凭 Errno 99 下根因结论；须结合端口计数与连接复用配置取证。
4. 调整内核网络参数属于变更，须审批；报告须标注 ai_generated 与 requires_human_confirm。
