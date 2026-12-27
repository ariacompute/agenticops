---
type: runbook
title: Ubuntu CPU 高负载定界规范
description: Ubuntu 系统问题取证与处置条款
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: src-runbooks/ubuntu-cpu-triage
    resource: runbooks/ubuntu-cpu-triage
    title: Ubuntu RCA 演练样本 runbooks/ubuntu-cpu-triage
---
# Ubuntu CPU 高负载定界规范

1. 先用 load1 与基线窗对比确认起始时刻，再用 ps/top 按 %CPU 排序定位具体进程，不得仅凭 load 高就归因于硬件故障。
2. 同窗检查内存、磁盘 iowait 与 systemd 单元状态，排除内存耗尽、I/O 阻塞与服务崩溃等反证。
3. 禁止仅凭相关性下根因结论；须记录支持证据、反证、置信度与降级条件。
4. 终止失控进程属于生产变更，须值班审批；不得在定界阶段直接杀进程或改 cron。
