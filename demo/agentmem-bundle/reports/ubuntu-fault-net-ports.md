---
type: report
title: Ubuntu 瞬态端口耗尽导致出站连接失败 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: src-reports/ubuntu-fault-net-ports
    resource: reports/ubuntu-fault-net-ports
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-net-ports
---
# Ubuntu 瞬态端口耗尽导致出站连接失败 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 14:57-15:01 | UTC TIME_WAIT 基线 320-355 |
| 15:02 | UTC 短连接出站请求激增，TIME_WAIT 升至 9840 |
| 15:05 | UTC 瞬态端口耗尽，应用报 Errno 99，conntrack 表满 |
| 15:20 | UTC 记录待审批的连接池复用与内核参数调整方案 |

ai_generated: true；requires_human_confirm: true。
