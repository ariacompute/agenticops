---
type: asset
title: db-primary 资产档案
description: 主数据库节点、责任人及上下游依赖
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-cmdb-db-primary
    resource: demo/assets/db-primary
    title: CMDB 资产档案 db-primary
graph:
  edges:
    - to: runbooks/connection-pool
      type: governed_by
      evidence: src-cmdb-db-primary
---
# db-primary

| 字段 | 值 |
| --- | --- |
| 所属系统 | 订单核心 |
| 节点 | db-primary |
| 责任人 | 数据库值班组 |
| 上游依赖 | api-gateway |
| 下游依赖 | order-service、billing-service |
| 连接池上限 | 200 active |
