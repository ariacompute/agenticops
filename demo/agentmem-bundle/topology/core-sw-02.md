---
type: switch
title: 核心交换机-02
description: 机房核心层备交换机，与核心交换机-01 组成冗余上联。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/core-sw-02
    resource: topology/core-sw-02
    title: 通用机房拓扑 topology/core-sw-02
graph:
  node:
    label: 核心交换机-02
    properties:
      ip: 10.0.0.2
      vlan: "VLAN10,VLAN20"
      bandwidth: 40Gbps
      owner: 网络运维组
      role: core
  edges:
---
# 核心交换机-02

机房核心层备交换机，与核心交换机-01 组成冗余上联。

概念 ID：`topology/core-sw-02`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.0.2 |
| vlan | "VLAN10,VLAN20" |
| bandwidth | 40Gbps |
| owner | 网络运维组 |
| role | core |

## 出边

| 关系 | 目标 |
| --- | --- |
| — | — |
