---
type: server
title: srv-05
description: 2U 存储型服务器，承载主数据库服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-05
    resource: topology/srv-05
    title: 通用机房拓扑 topology/srv-05
graph:
  node:
    label: srv-05
    properties:
      ip: 10.0.10.31
      rack: C
      u_position: U32-U33
      spec: 16 vCPU / 128 GiB / NVMe
      owner: 数据运维组
      role: server
  edges:
    - to: topology/rack-c
      type: mounted_in
      evidence: src-topology/srv-05
    - to: topology/svc-db
      type: hosts
      evidence: src-topology/srv-05
---
# srv-05

2U 存储型服务器，承载主数据库服务。

概念 ID：`topology/srv-05`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.31 |
| rack | C |
| u_position | U32-U33 |
| spec | 16 vCPU / 128 GiB / NVMe |
| owner | 数据运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | C 机柜 (`topology/rack-c`) |
| hosts | db-primary (`topology/svc-db`) |
