---
type: switch
title: 核心交换机-01
description: 机房核心层主交换机，承载全部接入交换机的上联与东西向流量。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/core-sw-01
    resource: topology/core-sw-01
    title: 通用机房拓扑 topology/core-sw-01
graph:
  node:
    label: 核心交换机-01
    properties:
      ip: 10.0.0.1
      vlan: "VLAN10,VLAN20"
      bandwidth: 40Gbps
      owner: 网络运维组
      role: core
  edges:
---
# 核心交换机-01

机房核心层主交换机，承载全部接入交换机的上联与东西向流量。

概念 ID：`topology/core-sw-01`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.0.1 |
| vlan | "VLAN10,VLAN20" |
| bandwidth | 40Gbps |
| owner | 网络运维组 |
| role | core |

## 出边

| 关系 | 目标 |
| --- | --- |
| — | — |
