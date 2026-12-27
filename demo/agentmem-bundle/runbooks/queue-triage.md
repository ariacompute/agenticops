---
type: runbook
title: 消息堆积联合诊断规范
description: 本体定位、下游校验、历史比对三步取证与降级规则
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-runbook-queue
    resource: demo/runbooks/queue-triage
    title: 联合诊断规范 v2
---
# 消息堆积联合诊断规范

1. 本体定位：确认队列对象与两个消费组的直接邻居。
2. 下游校验：核对消费速率与落库成功率；两者均正常时判为可观察的正常堆积，不升级。
3. 历史比对：与历史同时段基线对照，说明窗口可比性。
4. 任一步缺关键指标或两侧数据矛盾时降级为 low 并转人工，不得用估算值替代。
