---
type: service
title: job-worker
description: 异步作业处理服务，执行批处理与报表任务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/svc-worker
    resource: topology/svc-worker
    title: 通用机房拓扑 topology/svc-worker
graph:
  node:
    label: job-worker
    properties:
      port: 9090
      protocol: HTTP
      tier: worker
      owner: 平台运维组
      role: service
  edges:
    - to: topology/svc-db
      type: depends_on
      evidence: src-topology/svc-worker
---
# job-worker

异步作业处理服务，执行批处理与报表任务。

概念 ID：`topology/svc-worker`

## 属性

| 字段 | 值 |
| --- | --- |
| port | 9090 |
| protocol | HTTP |
| tier | worker |
| owner | 平台运维组 |
| role | service |

## 出边

| 关系 | 目标 |
| --- | --- |
| depends_on | db-primary (`topology/svc-db`) |
