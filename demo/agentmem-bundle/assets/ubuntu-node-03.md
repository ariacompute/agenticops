---
type: asset
title: ubuntu-node-03 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: src-assets/ubuntu-node-03
    resource: assets/ubuntu-node-03
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-03
graph:
  edges:
    - to: runbooks/ubuntu-oom-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-03
---
# ubuntu-node-03 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 数据库节点 |
| 节点 | ubuntu-node-03 |
| 责任人 | 数据库值班组 |
| 上游依赖 | api-gateway |
| 下游依赖 | order-service, billing-service |
| 规格/配置 | 4 vCPU / 2 GiB RAM / 1 GiB Swap |
