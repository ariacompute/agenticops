---
type: asset
title: ubuntu-node-13 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T20:01:00Z"
sources:
  - id: src-assets/ubuntu-node-13
    resource: assets/ubuntu-node-13
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-13
graph:
  edges:
    - to: runbooks/ubuntu-container-oom-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-13
---
# ubuntu-node-13 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 容器运行节点 |
| 节点 | ubuntu-node-13 |
| 责任人 | 平台运维值班组 |
| 上游依赖 | ingress |
| 下游依赖 | redis-cache |
| 规格/配置 | 4 vCPU / 8 GiB RAM / container memory limit 256 MiB |
