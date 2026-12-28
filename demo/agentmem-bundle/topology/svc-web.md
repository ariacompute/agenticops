---
type: service
title: web-frontend
description: 静态页面与前端资源服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/svc-web
    resource: topology/svc-web
    title: 通用机房拓扑 topology/svc-web
graph:
  node:
    label: web-frontend
    properties:
      port: 80
      protocol: HTTP
      tier: frontend
      owner: 应用运维组
      role: service
  edges:
    - to: topology/svc-api
      type: depends_on
      evidence: src-topology/svc-web
---
# web-frontend

静态页面与前端资源服务。

概念 ID：`topology/svc-web`

## 属性

| 字段 | 值 |
| --- | --- |
| port | 80 |
| protocol | HTTP |
| tier | frontend |
| owner | 应用运维组 |
| role | service |

## 出边

| 关系 | 目标 |
| --- | --- |
| depends_on | app-api (`topology/svc-api`) |
