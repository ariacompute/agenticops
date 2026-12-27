---
type: asset
title: ubuntu-node-12 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T19:03:00Z"
sources:
  - id: src-assets/ubuntu-node-12
    resource: assets/ubuntu-node-12
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-12
graph:
  edges:
    - to: runbooks/ubuntu-nginx-502-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-12
---
# ubuntu-node-12 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 Web 入口节点 |
| 节点 | ubuntu-node-12 |
| 责任人 | Web 运维值班组 |
| 上游依赖 | external-lb |
| 下游依赖 | app-worker:8080 |
| 规格/配置 | 4 vCPU / 8 GiB RAM / nginx 1.18 / proxy_read_timeout 5s |
