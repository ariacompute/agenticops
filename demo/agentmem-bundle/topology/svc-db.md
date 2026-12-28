---
type: service
title: db-primary
description: 主数据库服务，提供持久化存储。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/svc-db
    resource: topology/svc-db
    title: 通用机房拓扑 topology/svc-db
graph:
  node:
    label: db-primary
    properties:
      port: 5432
      protocol: PostgreSQL
      tier: data
      owner: 数据运维组
      role: service
  edges:
---
# db-primary

主数据库服务，提供持久化存储。

概念 ID：`topology/svc-db`

## 属性

| 字段 | 值 |
| --- | --- |
| port | 5432 |
| protocol | PostgreSQL |
| tier | data |
| owner | 数据运维组 |
| role | service |

## 出边

| 关系 | 目标 |
| --- | --- |
| — | — |
