---
type: asset
title: ubuntu-node-02 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T09:02:00Z"
sources:
  - id: src-assets/ubuntu-node-02
    resource: assets/ubuntu-node-02
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-02
graph:
  edges:
    - to: runbooks/ubuntu-softirq-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-02
---
# ubuntu-node-02 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 网络入口节点 |
| 节点 | ubuntu-node-02 |
| 责任人 | 网络运维值班组 |
| 上游依赖 | external-lb |
| 下游依赖 | nginx-edge, api-gateway |
| 规格/配置 | 4 vCPU / 8 GiB RAM / eth0 1 Gbps |
