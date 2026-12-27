---
type: log
title: db-primary 连接获取超时日志
description: 2026-12-23 09:58-10:16 UTC 与故障窗重叠的组件日志
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-log-pool-timeout
    resource: demo/logs/pool-timeout
    title: api-gateway 组件日志摘录
graph:
  edges:
    - to: assets/db-primary
      type: observed_in
      evidence: src-log-pool-timeout
    - to: reports/fault-2026-12-23
      type: summarized_in
      evidence: src-log-pool-timeout
---
# 连接获取超时日志

| 原始时间戳 (UTC) | 组件 | 级别 | 内容 |
| --- | --- | --- | --- |
| 09:58:12 | api-gateway | ERROR | acquire connection timeout after 3000ms (pool=200/200) |
| 10:00:47 | api-gateway | ERROR | acquire connection timeout after 3000ms (pool=200/200) |
| 10:15:52 | db-primary | INFO | connection pool restarted, active=88/200 |

同窗未出现网络错误或 DNS 失败日志。连接池线程堆栈样本缺失，需人工确认泄漏点。
