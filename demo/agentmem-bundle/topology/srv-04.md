---
type: server
title: srv-04
description: 2U 计算服务器，作为应用扩容备用节点。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-04
    resource: topology/srv-04
    title: 通用机房拓扑 topology/srv-04
graph:
  node:
    label: srv-04
    properties:
      ip: 10.0.10.22
      rack: B
      u_position: U30-U31
      spec: 32 vCPU / 64 GiB
      owner: 应用运维组
      role: server
  edges:
    - to: topology/rack-b
      type: mounted_in
      evidence: src-topology/srv-04
---
# srv-04

2U 计算服务器，作为应用扩容备用节点。

概念 ID：`topology/srv-04`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.22 |
| rack | B |
| u_position | U30-U31 |
| spec | 32 vCPU / 64 GiB |
| owner | 应用运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | B 机柜 (`topology/rack-b`) |
