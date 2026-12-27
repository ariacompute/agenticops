---
type: runbook
title: Ubuntu systemd 单元异常联合诊断条款
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: src-runbooks/ubuntu-systemd-triage
    resource: runbooks/ubuntu-systemd-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-systemd-triage
---
# Ubuntu systemd 单元异常联合诊断条款

1. 本体定位：先查 systemctl status 与 journalctl -u，确认失败退出码、StartLimit 与触发时序。
2. 下游校验：核对端口占用（ss -ltnp）、配置变更与依赖单元状态，排除资源耗尽反证。
3. 历史比对：与基线重启次数和最近部署记录比对，区分配置错误与代码缺陷。
4. 重启服务或改动 unit 文件属于生产变更，须审批；不得在定界阶段直接 systemctl restart。
