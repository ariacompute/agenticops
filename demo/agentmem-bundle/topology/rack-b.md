---
type: rack
title: B 机柜
description: 应用服务机柜，承载 API 与计算节点。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/rack-b
    resource: topology/rack-b
    title: 通用机房拓扑 topology/rack-b
graph:
  node:
    label: B 机柜
    properties:
      site: 通用机房A
      u_height: 42U
      owner: 机房设施组
      role: rack
  edges:
---
# B 机柜

应用服务机柜，承载 API 与计算节点。

概念 ID：`topology/rack-b`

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
