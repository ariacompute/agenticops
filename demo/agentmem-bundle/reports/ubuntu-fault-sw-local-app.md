---
type: report
title: Ubuntu 本地 Python 应用内存泄漏与线程死锁 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: src-reports/ubuntu-fault-sw-local-app
    resource: reports/ubuntu-fault-sw-local-app
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-sw-local-app
---
# Ubuntu 本地 Python 应用内存泄漏与线程死锁 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 20:57-21:01 | UTC RSS 基线 176-180 MiB，任务完成 120/min |
| 21:02 | UTC 缓存字典无上限增长，RSS 升至 410 MiB |
| 21:10 | UTC 线程死锁 300s，任务完成速率降至 0，RSS 1120 MiB |
| 21:25 | UTC 形成待复核的缓存上限与堆栈采样建议 |

ai_generated: true；requires_human_confirm: true。
