---
type: report
title: Ubuntu Nginx 502：上游应用连接超时 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T19:03:00Z"
sources:
  - id: src-reports/ubuntu-fault-sw-web
    resource: reports/ubuntu-fault-sw-web
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-sw-web
---
# Ubuntu Nginx 502：上游应用连接超时 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 18:58-19:02 | UTC 502 基线 0.1%-0.2%，upstream P95 0.12s |
| 19:03 | UTC 上游慢查询增长，502 升至 7.4% |
| 19:07 | UTC upstream_response_time 达 5.02s，触发 proxy_read_timeout 5s |
| 19:18 | UTC 形成待复核的上游性能排查与超时评估建议 |

ai_generated: true；requires_human_confirm: true。
