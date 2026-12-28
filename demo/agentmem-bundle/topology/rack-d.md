---
type: rack
title: D 机柜
description: 后台任务机柜，承载异步工作节点与备用服务器。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/rack-d
    resource: topology/rack-d
    title: 通用机房拓扑 topology/rack-d
graph:
  node:
    label: D 机柜
    properties:
      site: 通用机房A
      u_height: 42U
      owner: 机房设施组
      role: rack
  edges:
---
# D 机柜

后台任务机柜，承载异步工作节点与备用服务器。

概念 ID：`topology/rack-d`

## 属性

| 字段 | 值 |
| --- | --- |
| site | 通用机房A |
| u_height | 42U |
| owner | 机房设施组 |
| role | rack |

## 出边

| 关系 | 目标 |
| --- | --- |
| — | — |
