---
type: asset
title: ubuntu-node-05 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: src-assets/ubuntu-node-05
    resource: assets/ubuntu-node-05
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-05
graph:
  edges:
    - to: runbooks/ubuntu-disk-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-05
---
# ubuntu-node-05 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 Web 节点 |
| 节点 | ubuntu-node-05 |
| 责任人 | Web 运维值班组 |
| 上游依赖 | external-lb |
| 下游依赖 | app-worker |
| 规格/配置 | 4 vCPU / 8 GiB RAM / 20 GiB / (ext4) |
