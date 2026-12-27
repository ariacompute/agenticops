---
type: report
title: Ubuntu 容器内进程 OOMKilled 与反复重启 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T20:01:00Z"
sources:
  - id: src-reports/ubuntu-fault-sw-container
    resource: reports/ubuntu-fault-sw-container
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-sw-container
---
# Ubuntu 容器内进程 OOMKilled 与反复重启 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 19:56-20:00 | UTC 容器内存基线 96-102 MiB / 256 MiB |
| 20:01 | UTC 请求量上升，容器内存升至 198 MiB |
| 20:04 | UTC 命中 256 MiB cgroup 限额，exit 137 OOMKilled，15 分钟累计 4 次 |
| 20:16 | UTC 形成待审批的限额评估与泄漏排查建议 |

ai_generated: true；requires_human_confirm: true。
