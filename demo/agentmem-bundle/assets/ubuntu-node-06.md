---
type: asset
title: ubuntu-node-06 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: src-assets/ubuntu-node-06
    resource: assets/ubuntu-node-06
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-06
graph:
  edges:
    - to: runbooks/ubuntu-inode-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-06
---
# ubuntu-node-06 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 缓存/批处理节点 |
| 节点 | ubuntu-node-06 |
| 责任人 | 系统运维值班组 |
| 上游依赖 | batch-scheduler |
| 下游依赖 | report-service |
| 规格/配置 | 4 vCPU / 8 GiB RAM / 512 MiB 小文件分区 (mkfs.ext4 -N 512) |
