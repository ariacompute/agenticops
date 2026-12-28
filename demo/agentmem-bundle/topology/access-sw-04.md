---
type: switch
title: 接入交换机-04
description: D 机柜接入交换机，双上联至两台核心交换机。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/access-sw-04
    resource: topology/access-sw-04
    title: 通用机房拓扑 topology/access-sw-04
graph:
  node:
    label: 接入交换机-04
    properties:
      ip: 10.0.1.4
      vlan: VLAN20
      bandwidth: 10Gbps
      owner: 网络运维组
      role: access
      rack: D
  edges:
    - to: topology/core-sw-01
      type: uplinks_to
      evidence: src-topology/access-sw-04
    - to: topology/core-sw-02
      type: uplinks_to
      evidence: src-topology/access-sw-04
    - to: topology/srv-07
      type: connected_to
      evidence: src-topology/access-sw-04
    - to: topology/srv-08
      type: connected_to
      evidence: src-topology/access-sw-04
---
# 接入交换机-04

D 机柜接入交换机，双上联至两台核心交换机。

概念 ID：`topology/access-sw-04`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.1.4 |
| vlan | VLAN20 |
| bandwidth | 10Gbps |
| owner | 网络运维组 |
| role | access |
| rack | D |

## 出边

| 关系 | 目标 |
| --- | --- |
| uplinks_to | 核心交换机-01 (`topology/core-sw-01`) |
| uplinks_to | 核心交换机-02 (`topology/core-sw-02`) |
| connected_to | srv-07 (`topology/srv-07`) |
| connected_to | srv-08 (`topology/srv-08`) |
