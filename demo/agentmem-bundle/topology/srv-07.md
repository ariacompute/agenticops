---
type: server
title: srv-07
description: 2U 通用服务器，承载异步任务服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-07
    resource: topology/srv-07
    title: 通用机房拓扑 topology/srv-07
graph:
  node:
    label: srv-07
    properties:
      ip: 10.0.10.41
      rack: D
      u_position: U32-U33
      spec: 16 vCPU / 32 GiB
      owner: 平台运维组
      role: server
  edges:
    - to: topology/rack-d
      type: mounted_in
      evidence: src-topology/srv-07
    - to: topology/svc-worker
      type: hosts
      evidence: src-topology/srv-07
---
# srv-07

2U 通用服务器，承载异步任务服务。

概念 ID：`topology/srv-07`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.41 |
| rack | D |
| u_position | U32-U33 |
| spec | 16 vCPU / 32 GiB |
| owner | 平台运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | D 机柜 (`topology/rack-d`) |
| hosts | job-worker (`topology/svc-worker`) |
