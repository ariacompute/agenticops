---
type: service
title: redis-cache
description: 分布式缓存服务，缓解数据库读取压力。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/svc-cache
    resource: topology/svc-cache
    title: 通用机房拓扑 topology/svc-cache
graph:
  node:
    label: redis-cache
    properties:
      port: 6379
      protocol: RESP
      tier: data
      owner: 数据运维组
      role: service
  edges:
---
# redis-cache

分布式缓存服务，缓解数据库读取压力。

概念 ID：`topology/svc-cache`

## 属性

| 字段 | 值 |
| --- | --- |
| port | 6379 |
| protocol | RESP |
| tier | data |
| owner | 数据运维组 |
| role | service |

## 出边

| 关系 | 目标 |
| --- | --- |
| — | — |
