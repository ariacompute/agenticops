---
type: server
title: srv-01
description: 2U 通用服务器，承载入口网关服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-01
    resource: topology/srv-01
    title: 通用机房拓扑 topology/srv-01
graph:
  node:
    label: srv-01
    properties:
      ip: 10.0.10.11
      rack: A
      u_position: U32-U33
      spec: 16 vCPU / 32 GiB
      owner: 平台运维组
      role: server
  edges:
    - to: topology/rack-a
      type: mounted_in
      evidence: src-topology/srv-01
    - to: topology/svc-gateway
      type: hosts
      evidence: src-topology/srv-01
---
# srv-01

2U 通用服务器，承载入口网关服务。

概念 ID：`topology/srv-01`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.11 |
| rack | A |
| u_position | U32-U33 |
| spec | 16 vCPU / 32 GiB |
| owner | 平台运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | A 机柜 (`topology/rack-a`) |
| hosts | api-gateway (`topology/svc-gateway`) |
