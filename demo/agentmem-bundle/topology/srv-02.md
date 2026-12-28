---
type: server
title: srv-02
description: 2U 通用服务器，承载静态 Web 服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/srv-02
    resource: topology/srv-02
    title: 通用机房拓扑 topology/srv-02
graph:
  node:
    label: srv-02
    properties:
      ip: 10.0.10.12
      rack: A
      u_position: U30-U31
      spec: 16 vCPU / 32 GiB
      owner: 平台运维组
      role: server
  edges:
    - to: topology/rack-a
      type: mounted_in
      evidence: src-topology/srv-02
    - to: topology/svc-web
      type: hosts
      evidence: src-topology/srv-02
---
# srv-02

2U 通用服务器，承载静态 Web 服务。

概念 ID：`topology/srv-02`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.10.12 |
| rack | A |
| u_position | U30-U31 |
| spec | 16 vCPU / 32 GiB |
| owner | 平台运维组 |
| role | server |

## 出边

| 关系 | 目标 |
| --- | --- |
| mounted_in | A 机柜 (`topology/rack-a`) |
| hosts | web-frontend (`topology/svc-web`) |
