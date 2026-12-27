---
type: asset
title: ubuntu-node-14 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: src-assets/ubuntu-node-14
    resource: assets/ubuntu-node-14
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-14
graph:
  edges:
    - to: runbooks/ubuntu-local-app-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-14
---
# ubuntu-node-14 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 本地应用节点 |
| 节点 | ubuntu-node-14 |
| 责任人 | 应用研发值班组 |
| 上游依赖 | batch-scheduler |
| 下游依赖 | report-storage |
| 规格/配置 | 4 vCPU / 8 GiB RAM / Python 3.10 report-worker |
