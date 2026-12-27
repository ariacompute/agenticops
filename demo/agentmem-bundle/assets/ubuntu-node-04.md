---
type: asset
title: ubuntu-node-04 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: src-assets/ubuntu-node-04
    resource: assets/ubuntu-node-04
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-04
graph:
  edges:
    - to: runbooks/ubuntu-swap-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-04
---
# ubuntu-node-04 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 应用节点 |
| 节点 | ubuntu-node-04 |
| 责任人 | 系统运维值班组 |
| 上游依赖 | nginx-edge |
| 下游依赖 | cache-redis |
| 规格/配置 | 4 vCPU / 2 GiB RAM / 2 GiB Swap (swappiness 60) |
