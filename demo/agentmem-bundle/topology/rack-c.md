---
type: rack
title: C 机柜
description: 数据服务机柜，承载数据库与缓存节点。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/rack-c
    resource: topology/rack-c
    title: 通用机房拓扑 topology/rack-c
graph:
  node:
    label: C 机柜
    properties:
      site: 通用机房A
      u_height: 42U
      owner: 机房设施组
      role: rack
  edges:
---
# C 机柜

数据服务机柜，承载数据库与缓存节点。

概念 ID：`topology/rack-c`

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
