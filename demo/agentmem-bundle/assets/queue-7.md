---
type: asset
title: queue-7 消息队列资产档案
description: 订单事件队列及两个消费组的依赖与治理条款
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-cmdb-queue-7
    resource: demo/assets/queue-7
    title: CMDB 资产档案 queue-7
graph:
  edges:
    - to: runbooks/queue-triage
      type: governed_by
      evidence: src-cmdb-queue-7
---
# queue-7

| 字段 | 值 |
| --- | --- |
| 所属系统 | 订单核心 |
| 节点 | queue-7 |
| 责任人 | 消息平台值班组 |
| 上游 | order-service |
| 下游消费组 | billing-consumer、analytics-consumer |
| 历史同时段基线 | 12000 条积压（消费速率 1200/s） |
