---
type: switch
title: 接入交换机-03
description: C 机柜接入交换机，双上联至两台核心交换机。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/access-sw-03
    resource: topology/access-sw-03
    title: 通用机房拓扑 topology/access-sw-03
graph:
  node:
    label: 接入交换机-03
    properties:
      ip: 10.0.1.3
      vlan: VLAN20
      bandwidth: 10Gbps
      owner: 网络运维组
      role: access
      rack: C
  edges:
    - to: topology/core-sw-01
      type: uplinks_to
      evidence: src-topology/access-sw-03
    - to: topology/core-sw-02
      type: uplinks_to
      evidence: src-topology/access-sw-03
    - to: topology/srv-05
      type: connected_to
      evidence: src-topology/access-sw-03
    - to: topology/srv-06
      type: connected_to
      evidence: src-topology/access-sw-03
---
# 接入交换机-03

C 机柜接入交换机，双上联至两台核心交换机。

概念 ID：`topology/access-sw-03`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.1.3 |
| vlan | VLAN20 |
| bandwidth | 10Gbps |
| owner | 网络运维组 |
| role | access |
| rack | C |

## 出边

| 关系 | 目标 |
| --- | --- |
| uplinks_to | 核心交换机-01 (`topology/core-sw-01`) |
| uplinks_to | 核心交换机-02 (`topology/core-sw-02`) |
| connected_to | srv-05 (`topology/srv-05`) |
| connected_to | srv-06 (`topology/srv-06`) |
