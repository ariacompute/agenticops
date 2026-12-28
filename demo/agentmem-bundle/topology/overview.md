---
type: report
title: 通用机房服务器拓扑总览
description: 核心交换机 / 接入交换机 / 机柜 / 物理服务器 / 业务服务五层通用机房拓扑；作为 agentmem OKF 图谱与 Web 演示前端的单一数据源。
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-28T00:00:00Z"
sources:
  - id: src-topology/overview
    resource: topology/overview
    title: 通用机房拓扑总览
---
# 通用机房服务器拓扑总览

核心交换机 / 接入交换机 / 机柜 / 物理服务器 / 业务服务五层通用机房拓扑；作为 agentmem OKF 图谱与 Web 演示前端的单一数据源。

## 节点清单

| 类型 | 名称 | 概念 ID | 出边 |
| --- | --- | --- | --- |
| switch | 核心交换机-01 | `topology/core-sw-01` | 0 |
| switch | 核心交换机-02 | `topology/core-sw-02` | 0 |
| switch | 接入交换机-01 | `topology/access-sw-01` | 4 |
| switch | 接入交换机-02 | `topology/access-sw-02` | 4 |
| switch | 接入交换机-03 | `topology/access-sw-03` | 4 |
| switch | 接入交换机-04 | `topology/access-sw-04` | 4 |
| rack | A 机柜 | `topology/rack-a` | 0 |
| rack | B 机柜 | `topology/rack-b` | 0 |
| rack | C 机柜 | `topology/rack-c` | 0 |
| rack | D 机柜 | `topology/rack-d` | 0 |
| server | srv-01 | `topology/srv-01` | 2 |
| server | srv-02 | `topology/srv-02` | 2 |
| server | srv-03 | `topology/srv-03` | 2 |
| server | srv-04 | `topology/srv-04` | 1 |
| server | srv-05 | `topology/srv-05` | 2 |
| server | srv-06 | `topology/srv-06` | 2 |
| server | srv-07 | `topology/srv-07` | 2 |
| server | srv-08 | `topology/srv-08` | 1 |
| service | api-gateway | `topology/svc-gateway` | 2 |
| service | web-frontend | `topology/svc-web` | 1 |
| service | app-api | `topology/svc-api` | 3 |
| service | db-primary | `topology/svc-db` | 0 |
| service | redis-cache | `topology/svc-cache` | 0 |
| service | job-worker | `topology/svc-worker` | 1 |

## Mermaid 拓扑图

```mermaid
flowchart TB
  topology_core-sw-01["核心交换机-01 (switch)"]
  topology_core-sw-02["核心交换机-02 (switch)"]
  topology_access-sw-01["接入交换机-01 (switch)"]
  topology_access-sw-02["接入交换机-02 (switch)"]
  topology_access-sw-03["接入交换机-03 (switch)"]
  topology_access-sw-04["接入交换机-04 (switch)"]
  topology_rack-a["A 机柜 (rack)"]
  topology_rack-b["B 机柜 (rack)"]
  topology_rack-c["C 机柜 (rack)"]
  topology_rack-d["D 机柜 (rack)"]
  topology_srv-01["srv-01 (server)"]
  topology_srv-02["srv-02 (server)"]
  topology_srv-03["srv-03 (server)"]
  topology_srv-04["srv-04 (server)"]
  topology_srv-05["srv-05 (server)"]
  topology_srv-06["srv-06 (server)"]
  topology_srv-07["srv-07 (server)"]
  topology_srv-08["srv-08 (server)"]
  topology_svc-gateway["api-gateway (service)"]
  topology_svc-web["web-frontend (service)"]
  topology_svc-api["app-api (service)"]
  topology_svc-db["db-primary (service)"]
  topology_svc-cache["redis-cache (service)"]
  topology_svc-worker["job-worker (service)"]
  topology_access-sw-01 -->|uplinks_to| topology_core-sw-01
  topology_access-sw-01 -->|uplinks_to| topology_core-sw-02
  topology_access-sw-01 -->|connected_to| topology_srv-01
  topology_access-sw-01 -->|connected_to| topology_srv-02
  topology_access-sw-02 -->|uplinks_to| topology_core-sw-01
  topology_access-sw-02 -->|uplinks_to| topology_core-sw-02
  topology_access-sw-02 -->|connected_to| topology_srv-03
  topology_access-sw-02 -->|connected_to| topology_srv-04
  topology_access-sw-03 -->|uplinks_to| topology_core-sw-01
  topology_access-sw-03 -->|uplinks_to| topology_core-sw-02
  topology_access-sw-03 -->|connected_to| topology_srv-05
  topology_access-sw-03 -->|connected_to| topology_srv-06
  topology_access-sw-04 -->|uplinks_to| topology_core-sw-01
  topology_access-sw-04 -->|uplinks_to| topology_core-sw-02
  topology_access-sw-04 -->|connected_to| topology_srv-07
  topology_access-sw-04 -->|connected_to| topology_srv-08
  topology_srv-01 -->|mounted_in| topology_rack-a
  topology_srv-01 -->|hosts| topology_svc-gateway
  topology_srv-02 -->|mounted_in| topology_rack-a
  topology_srv-02 -->|hosts| topology_svc-web
  topology_srv-03 -->|mounted_in| topology_rack-b
  topology_srv-03 -->|hosts| topology_svc-api
  topology_srv-04 -->|mounted_in| topology_rack-b
  topology_srv-05 -->|mounted_in| topology_rack-c
  topology_srv-05 -->|hosts| topology_svc-db
  topology_srv-06 -->|mounted_in| topology_rack-c
  topology_srv-06 -->|hosts| topology_svc-cache
  topology_srv-07 -->|mounted_in| topology_rack-d
  topology_srv-07 -->|hosts| topology_svc-worker
  topology_srv-08 -->|mounted_in| topology_rack-d
  topology_svc-gateway -->|depends_on| topology_svc-web
  topology_svc-gateway -->|depends_on| topology_svc-api
  topology_svc-web -->|depends_on| topology_svc-api
  topology_svc-api -->|depends_on| topology_svc-db
  topology_svc-api -->|depends_on| topology_svc-cache
  topology_svc-api -->|depends_on| topology_svc-worker
  topology_svc-worker -->|depends_on| topology_svc-db
```

查询示例：`核心交换机 接入交换机 机架 服务器 拓扑`
