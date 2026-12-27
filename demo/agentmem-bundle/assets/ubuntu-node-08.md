---
type: asset
title: ubuntu-node-08 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: src-assets/ubuntu-node-08
    resource: assets/ubuntu-node-08
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-08
graph:
  edges:
    - to: runbooks/ubuntu-ports-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-08
---
# ubuntu-node-08 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 网关节点 |
| 节点 | ubuntu-node-08 |
| 责任人 | 网络运维值班组 |
| 上游依赖 | app-worker |
| 下游依赖 | payment-api, auth-api |
| 规格/配置 | 4 vCPU / 8 GiB RAM / ip_local_port_range 32768-60999 |
