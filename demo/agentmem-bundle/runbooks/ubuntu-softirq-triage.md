---
type: runbook
title: Ubuntu 软中断风暴联合诊断条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: src-runbooks/ubuntu-softirq-triage
    resource: runbooks/ubuntu-softirq-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-softirq-triage
---
# Ubuntu 软中断风暴联合诊断条款

1. 本体定位：先读 /proc/softirqs 与 /proc/interrupts，确认 NET_RX/TIMER 等具体软中断类型与 CPU 分布。
2. 下游校验：核对网卡丢包、ring buffer 与下游 nginx 错误日志，排除用户态进程失控与内存/磁盘瓶颈。
3. 历史比对：与基线窗口的软中断增量对比，增长超过 10 倍且 ksoftirqd 占满 CPU 时优先定界为软中断风暴。
4. 调优 IRQ 亲和性或网卡队列属于变更，须审批；证据不足时按 joint-diagnosis 降级转人工。
