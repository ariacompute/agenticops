---
type: runbook
title: Ubuntu Swap 抖动联合诊断条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: src-runbooks/ubuntu-swap-triage
    resource: runbooks/ubuntu-swap-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-swap-triage
---
# Ubuntu Swap 抖动联合诊断条款

1. 本体定位：对比 vmstat si/so 与 Swap used 基线，确认是否发生持续换入换出而非一次性分配。
2. 下游校验：关联 page allocation stalls 与 kswapd0 CPU，检查是否伴随 OOM kill 或磁盘错误作为反证。
3. 历史比对：与同节点历史内存曲线比对，判断是内存泄漏还是突发工作集超过物理内存。
4. 调整 swappiness 或扩容内存须审批；证据不足时降级转人工。
