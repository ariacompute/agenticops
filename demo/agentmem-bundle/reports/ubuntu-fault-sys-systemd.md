---
type: report
title: Ubuntu systemd 服务反复重启（start-limit hit） 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: src-reports/ubuntu-fault-sys-systemd
    resource: reports/ubuntu-fault-sys-systemd
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-sys-systemd
---
# Ubuntu systemd 服务反复重启（start-limit hit） 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 15:55-15:59 | UTC orders-api.service 无重启 |
| 16:01:11 | UTC 主进程 status=1/FAILURE，日志指向 8080 端口占用 |
| 16:01:42 | UTC 触发 start-limit-hit，unit 进入 failed |
| 16:15 | UTC 形成待复核的端口冲突排查与发布回滚建议 |

ai_generated: true；requires_human_confirm: true。
