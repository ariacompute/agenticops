---
type: service
title: api-gateway
description: 统一入口网关，路由至 Web 与 API 服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/svc-gateway
    resource: topology/svc-gateway
    title: 通用机房拓扑 topology/svc-gateway
graph:
  node:
    label: api-gateway
    properties:
      port: 443
      protocol: HTTPS
      tier: edge
      owner: 平台运维组
      role: service
  edges:
    - to: topology/svc-web
      type: depends_on
      evidence: src-topology/svc-gateway
    - to: topology/svc-api
      type: depends_on
      evidence: src-topology/svc-gateway
---
# api-gateway

统一入口网关，路由至 Web 与 API 服务。

概念 ID：`topology/svc-gateway`

## 属性

| 字段 | 值 |
| --- | --- |
| port | 443 |
| protocol | HTTPS |
| tier | edge |
| owner | 平台运维组 |
| role | service |

## 出边

| 关系 | 目标 |
| --- | --- |
| depends_on | web-frontend (`topology/svc-web`) |
| depends_on | app-api (`topology/svc-api`) |
