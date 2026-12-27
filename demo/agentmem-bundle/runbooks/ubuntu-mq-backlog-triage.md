---
type: runbook
title: Ubuntu 消息队列积压联合诊断条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: src-runbooks/ubuntu-mq-backlog-triage
    resource: runbooks/ubuntu-mq-backlog-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-mq-backlog-triage
---
# Ubuntu 消息队列积压联合诊断条款

1. 本体定位：先查队列深度、入队速率与消费者速率，确认积压是消费停滞还是生产突增。
2. 下游校验：核对消费者心跳、连接状态与磁盘告警，排除 broker 宕机、网络分区与内存耗尽。
3. 历史比对：与基线队列深度及历史消费速率比对，输出拓扑爆炸半径与受影响下游。
4. 扩容消费者或清理队列属于变更，须审批；证据不足时降级转人工。
