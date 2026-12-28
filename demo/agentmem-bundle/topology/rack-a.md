---
type: rack
title: A 机柜
description: 入口业务机柜，承载网关与静态 Web 服务。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/rack-a
    resource: topology/rack-a
    title: 通用机房拓扑 topology/rack-a
graph:
  node:
    label: A 机柜
    properties:
      site: 通用机房A
      u_height: 42U
      owner: 机房设施组
      role: rack
  edges:
---
# A 机柜

入口业务机柜，承载网关与静态 Web 服务。

概念 ID：`topology/rack-a`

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
