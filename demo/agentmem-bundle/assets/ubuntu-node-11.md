---
type: asset
title: ubuntu-node-11 资产档案
description: Ubuntu 节点资产档案、责任人及上下游依赖
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T18:02:00Z"
sources:
  - id: src-assets/ubuntu-node-11
    resource: assets/ubuntu-node-11
    title: Ubuntu RCA 演练样本 assets/ubuntu-node-11
graph:
  edges:
    - to: runbooks/ubuntu-mq-backlog-triage
      type: governed_by
      evidence: src-assets/ubuntu-node-11
---
# ubuntu-node-11 资产档案

| 字段 | 值 |
| --- | --- |
| 所属系统 | Ubuntu 22.04 消息中间件节点 |
| 节点 | ubuntu-node-11 |
| 责任人 | 中间件值班组 |
| 上游依赖 | order-service |
| 下游依赖 | worker-pool, report-service |
| 规格/配置 | 4 vCPU / 8 GiB RAM / 30 GiB MQ 数据盘 / rabbitmq-server |
