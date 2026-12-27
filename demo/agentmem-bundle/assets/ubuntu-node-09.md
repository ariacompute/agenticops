---
type: asset
title: ubuntu-node-09 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: src-assets/ubuntu-node-09
    resource: assets/ubuntu-node-09
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-09
graph:
  edges:
    - to: runbooks/ubuntu-systemd-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-09
---
# ubuntu-node-09 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 服务节点 |
| 节点 | ubuntu-node-09 |
| 责任人 | 应用运维值班组 |
| 上游依赖 | nginx-edge |
| 下游依赖 | order-db |
| 规格/配置 | 4 vCPU / 8 GiB RAM / systemd 249 |
