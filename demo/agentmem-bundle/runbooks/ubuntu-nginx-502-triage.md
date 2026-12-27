---
type: runbook
title: Ubuntu Nginx 502 故障报告与定界条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T19:03:00Z"
sources:
  - id: src-runbooks/ubuntu-nginx-502-triage
    resource: runbooks/ubuntu-nginx-502-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-nginx-502-triage
---
# Ubuntu Nginx 502 故障报告与定界条款

1. 先查 nginx error.log 的 upstream 错误码与 upstream_response_time，区分连接失败、读超时与主动重置。
2. 下游校验：核对上游应用日志与超时配置，排查主机资源、网络中断与证书错误作为反证。
3. 报告草稿预填待复核字段，标注 ai_generated 与 requires_human_confirm；不得直接改超时或重启服务。
