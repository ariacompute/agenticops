---
type: alert
title: alert-ubuntu-sw-web Ubuntu Nginx 502：上游应用连接超时
description: "P1 告警，对象 ubuntu-node-12，首次时间 2026-12-25T19:03:00Z，末次时间 2026-12-25T19:18:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T19:03:00Z"
sources:
  - id: src-alert-ubuntu-sw-web
    resource: alert-ubuntu-sw-web
    title: Ubuntu RCA 演练样本 alert-ubuntu-sw-web
graph:
  edges:
    - to: assets/ubuntu-node-12
      type: affects
      evidence: src-alert-ubuntu-sw-web
    - to: logs/log-ubuntu-sw-web-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-web
    - to: logs/log-ubuntu-sw-web-main
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-web
    - to: reports/ubuntu-fault-sw-web
      type: summarized_in
      evidence: src-alert-ubuntu-sw-web
---
# alert-ubuntu-sw-web Ubuntu Nginx 502：上游应用连接超时

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-sw-web |
| 对象 | ubuntu-node-12 |
| 级别 | P1 |
| 首次时间 | 2026-12-25T19:03:00Z |
| 末次时间 | 2026-12-25T19:18:00Z |
| 现象 | Nginx 502 占比由 0.1% 升至 23%，upstream timed out 频繁出现 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
