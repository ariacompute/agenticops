---
type: runbook
title: 生产配置变更审批规范
description: 连接池上限调整及生产配置变更的审批与预发验证要求
visibility: public
verified:
  - by: human:ops-oncall
    at: 2026-12-23T10:20:00Z
sources:
  - id: src-runbook-change
    resource: demo/runbooks/change-approval
    title: 变更管理制度 v5
---
# 生产配置变更审批规范

连接池上限调整需先在预发验证，生产变更须走值班审批，审批记录需附预发验证结果与回滚方案。
未经审批不得由自动处置流程直接修改生产配置。
