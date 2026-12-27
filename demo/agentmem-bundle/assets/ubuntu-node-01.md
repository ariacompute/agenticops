---
type: asset
title: ubuntu-node-01 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: src-assets/ubuntu-node-01
    resource: assets/ubuntu-node-01
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-01
graph:
  edges:
    - to: runbooks/ubuntu-cpu-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-01
---
# ubuntu-node-01 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 通用业务节点 |
| 节点 | ubuntu-node-01 |
| 责任人 | 系统运维值班组 |
| 上游依赖 | bastion, ci-runner |
| 下游依赖 | nginx-edge, app-worker |
| 规格/配置 | 4 vCPU / 8 GiB RAM / 100 GiB SSD |
