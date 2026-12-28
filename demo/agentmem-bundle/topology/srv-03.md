---
type: server
title: srv-03
description: 2U 计算服务器，承载业务 API 服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-03
    resource: topology/srv-03
    title: 通用机房拓扑 topology/srv-03
graph:
  node:
    label: srv-03
    properties:
      ip: 10.0.10.21
      rack: B
      u_position: U32-U33
      spec: 32 vCPU / 64 GiB
      owner: 应用运维组
      role: server
  edges:
    - to: topology/rack-b
      type: mounted_in
      evidence: src-topology/srv-03
    - to: topology/svc-api
      type: hosts
      evidence: src-topology/srv-03
---
# srv-03

2U 计算服务器，承载业务 API 服务。

概念 ID：`topology/srv-03`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.21 |
| rack | B |
| u_position | U32-U33 |
| spec | 32 vCPU / 64 GiB |
| owner | 应用运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | B 机柜 (`topology/rack-b`) |
| hosts | app-api (`topology/svc-api`) |
