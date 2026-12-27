---
type: asset
title: ubuntu-node-07 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T14:06:00Z"
sources:
  - id: src-assets/ubuntu-node-07
    resource: assets/ubuntu-node-07
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-07
graph:
  edges:
    - to: runbooks/ubuntu-iowait-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-07
---
# ubuntu-node-07 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 存储密集型节点 |
| 节点 | ubuntu-node-07 |
| 责任人 | 存储运维值班组 |
| 上游依赖 | api-gateway |
| 下游依赖 | mysql-node |
| 规格/配置 | 4 vCPU / 8 GiB RAM / 100 GiB SSD (写入限速 1 MB/s) |
