---
type: report
title: Ubuntu 根分区写满：nginx 访问日志未轮转 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: src-reports/ubuntu-fault-disk-full
    resource: reports/ubuntu-fault-disk-full
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-disk-full
---
# Ubuntu 根分区写满：nginx 访问日志未轮转 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 11:55-11:59 | UTC 根分区基线 58%-60% |
| 12:01-12:08 | UTC 访问日志持续增长，使用率升至 97% |
| 12:12 | UTC 使用率 100%，nginx 报 No space left on device |
| 12:25 | UTC 记录待审批的日志轮转与清理方案 |

ai_generated: true；requires_human_confirm: true。
