---
type: runbook
title: Ubuntu 本地应用异常知识问答条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T21:02:00Z"
sources:
  - id: src-runbooks/ubuntu-local-app-triage
    resource: runbooks/ubuntu-local-app-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-local-app-triage
---
# Ubuntu 本地应用异常知识问答条款

1. 先调用 check_answerable 判断现有告警、指标、日志与知识条目是否足以回答，再检索相关 runbook。
2. 事实与推断分离：RSS 曲线与线程阻塞日志属于 evidence，内存泄漏机制属于 reasoning_chain。
3. 知识引用必须写成 concept_id@version#content_hash，不得引用未检索内容；空结果不得解释为健康。
4. 代码修复与进程重启属于变更，须审批；输出须标注 ai_generated 与 requires_human_confirm。
