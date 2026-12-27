---
type: alert
title: db-primary 连接池耗尽导致接口超时
description: 2026-12-23 09:58 UTC 首报的 P1 告警，对象 db-primary，末次时间 10:16 UTC
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-alert-123
    resource: demo/alerts/alert-123
    title: 告警平台导出 alert-123
graph:
  edges:
    - to: assets/db-primary
      type: affects
      evidence: src-alert-123
    - to: logs/pool-timeout
      type: evidenced_by
      evidence: src-alert-123
    - to: reports/fault-2026-12-23
      type: summarized_in
      evidence: src-alert-123
---
# alert-123

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-123 |
| 对象 | db-primary |
| 级别 | P1 |
| 首次时间 | 2026-12-23T09:58:00Z |
| 末次时间 | 2026-12-23T10:16:00Z |
| 现象 | 网关接口超时率由 0.2% 升至 18%，连接池使用率 100% |

值班台记录：10:15 人工重启连接池后接口超时恢复，下游两个服务受影响约 18 分钟。
