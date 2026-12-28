---
type: server
title: srv-08
description: 2U 通用服务器，作为离线任务备用节点。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-08
    resource: topology/srv-08
    title: 通用机房拓扑 topology/srv-08
graph:
  node:
    label: srv-08
    properties:
      ip: 10.0.10.42
      rack: D
      u_position: U30-U31
      spec: 16 vCPU / 32 GiB
      owner: 平台运维组
      role: server
  edges:
    - to: topology/rack-d
      type: mounted_in
      evidence: src-topology/srv-08
---
# srv-08

2U 通用服务器，作为离线任务备用节点。

概念 ID：`topology/srv-08`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.42 |
| rack | D |
| u_position | U30-U31 |
| spec | 16 vCPU / 32 GiB |
| owner | 平台运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | D 机柜 (`topology/rack-d`) |
