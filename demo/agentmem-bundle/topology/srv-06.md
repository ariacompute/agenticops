---
type: server
title: srv-06
description: 2U 内存型服务器，承载缓存服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-06
    resource: topology/srv-06
    title: 通用机房拓扑 topology/srv-06
graph:
  node:
    label: srv-06
    properties:
      ip: 10.0.10.32
      rack: C
      u_position: U30-U31
      spec: 16 vCPU / 256 GiB
      owner: 数据运维组
      role: server
  edges:
    - to: topology/rack-c
      type: mounted_in
      evidence: src-topology/srv-06
    - to: topology/svc-cache
      type: hosts
      evidence: src-topology/srv-06
---
# srv-06

2U 内存型服务器，承载缓存服务。

概念 ID：`topology/srv-06`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.32 |
| rack | C |
| u_position | U30-U31 |
| spec | 16 vCPU / 256 GiB |
| owner | 数据运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | C 机柜 (`topology/rack-c`) |
| hosts | redis-cache (`topology/svc-cache`) |
