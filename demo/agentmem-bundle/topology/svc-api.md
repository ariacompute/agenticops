---
type: service
title: app-api
description: 核心业务 API 服务，读写数据库与缓存并投递后台任务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/svc-api
    resource: topology/svc-api
    title: 通用机房拓扑 topology/svc-api
graph:
  node:
    label: app-api
    properties:
      port: 8080
      protocol: HTTP
      tier: backend
      owner: 应用运维组
      role: service
  edges:
    - to: topology/svc-db
      type: depends_on
      evidence: src-topology/svc-api
    - to: topology/svc-cache
      type: depends_on
      evidence: src-topology/svc-api
    - to: topology/svc-worker
      type: depends_on
      evidence: src-topology/svc-api
---
# app-api

核心业务 API 服务，读写数据库与缓存并投递后台任务。

概念 ID：`topology/svc-api`

## 属性

| 字段 | 值 |
| --- | --- |
| port | 8080 |
| protocol | HTTP |
| tier | backend |
| owner | 应用运维组 |
| role | service |

## 出边

| 关系 | 目标 |
| --- | --- |
| depends_on | db-primary (`topology/svc-db`) |
| depends_on | redis-cache (`topology/svc-cache`) |
| depends_on | job-worker (`topology/svc-worker`) |
