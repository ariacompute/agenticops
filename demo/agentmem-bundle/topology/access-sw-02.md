---
type: switch
title: 接入交换机-02
description: B 机柜接入交换机，双上联至两台核心交换机。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/access-sw-02
    resource: topology/access-sw-02
    title: 通用机房拓扑 topology/access-sw-02
graph:
  node:
    label: 接入交换机-02
    properties:
      ip: 10.0.1.2
      vlan: VLAN10
      bandwidth: 10Gbps
      owner: 网络运维组
      role: access
      rack: B
  edges:
    - to: topology/core-sw-01
      type: uplinks_to
      evidence: src-topology/access-sw-02
    - to: topology/core-sw-02
      type: uplinks_to
      evidence: src-topology/access-sw-02
    - to: topology/srv-03
      type: connected_to
      evidence: src-topology/access-sw-02
    - to: topology/srv-04
      type: connected_to
      evidence: src-topology/access-sw-02
---
# 接入交换机-02

B 机柜接入交换机，双上联至两台核心交换机。

概念 ID：`topology/access-sw-02`

## 属性

| 字段 | 值 |
| --- | --- |
| ip | 10.0.1.2 |
| vlan | VLAN10 |
| bandwidth | 10Gbps |
| owner | 网络运维组 |
| role | access |
| rack | B |

## 出边

| 关系 | 目标 |
| --- | --- |
| uplinks_to | 核心交换机-01 (`topology/core-sw-01`) |
| uplinks_to | 核心交换机-02 (`topology/core-sw-02`) |
| connected_to | srv-03 (`topology/srv-03`) |
| connected_to | srv-04 (`topology/srv-04`) |
