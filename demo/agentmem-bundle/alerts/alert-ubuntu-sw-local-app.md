---
type: alert
title: alert-ubuntu-sw-local-app Ubuntu 本地 Python 应用内存泄漏与线程死锁
description: "P3 告警，对象 ubuntu-node-14，首次时间 2026-12-25T21:02:00Z，末次时间 2026-12-25T21:25:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: src-alert-ubuntu-sw-local-app
    resource: alert-ubuntu-sw-local-app
    title: Ubuntu RCA 演练样本 alert-ubuntu-sw-local-app
graph:
  edges:
    - to: assets/ubuntu-node-14
      type: affects
      evidence: src-alert-ubuntu-sw-local-app
    - to: logs/log-ubuntu-sw-local-app-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-local-app
    - to: logs/log-ubuntu-sw-local-app-main
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-local-app
    - to: reports/ubuntu-fault-sw-local-app
      type: summarized_in
      evidence: src-alert-ubuntu-sw-local-app
---
# alert-ubuntu-sw-local-app Ubuntu 本地 Python 应用内存泄漏与线程死锁

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-sw-local-app |
| 对象 | ubuntu-node-14 |
| 级别 | P3 |
| 首次时间 | 2026-12-25T21:02:00Z |
| 末次时间 | 2026-12-25T21:25:00Z |
| 现象 | report-worker RSS 由 180 MiB 增至 1.6 GiB，任务队列停滞且无崩溃 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
