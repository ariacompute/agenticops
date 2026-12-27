---
type: report
title: Ubuntu 消息队列积压与磁盘告警（消费者停滞） 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: src-reports/ubuntu-fault-sw-mq
    resource: reports/ubuntu-fault-sw-mq
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-sw-mq
---
# Ubuntu 消息队列积压与磁盘告警（消费者停滞） 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 17:57-18:01 | UTC 队列深度基线 120-145 |
| 18:02 | UTC 消费者心跳超时，broker 触发流控 |
| 18:08-18:15 | UTC 积压升至 48 万条，数据盘 91% |
| 18:20 | UTC 形成待复核的消费者恢复与磁盘扩容建议 |

ai_generated: true；requires_human_confirm: true。
