---
type: runbook
title: 数据库连接池故障处置规范
description: 连接池耗尽时的定界与处置条款，适用于订单核心库
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-runbook-pool
    resource: demo/runbooks/connection-pool
    title: 值班处置规范 v3
---
# 连接池故障处置规范

1. 先按告警 id、时间窗核对已入库告警、资产档案、指标与日志，缺一类须在 `missing_data` 中写明。
2. 连接池使用率 100% 且同窗出现 `acquire connection timeout`、未出现网络错误时，优先定界为连接池耗尽。
3. 禁止仅凭相关性下根因结论；须排查反证并记录置信度与降级条件。
4. 重启连接池属于生产变更，须经值班审批；报告发布与导出由人工完成。
