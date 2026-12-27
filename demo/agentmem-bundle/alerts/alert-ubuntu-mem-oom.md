---
type: alert
title: alert-ubuntu-mem-oom Ubuntu 内存耗尽触发 OOM killer 杀掉数据库进程
description: "P1 告警，对象 ubuntu-node-03，首次时间 2026-12-25T10:05:00Z，末次时间 2026-12-25T10:19:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T10:05:00Z"
sources:
  - id: src-alert-ubuntu-mem-oom
    resource: alert-ubuntu-mem-oom
    title: Ubuntu RCA 演练样本 alert-ubuntu-mem-oom
graph:
  edges:
    - to: assets/ubuntu-node-03
      type: affects
      evidence: src-alert-ubuntu-mem-oom
    - to: logs/log-ubuntu-mem-oom-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-mem-oom
    - to: logs/log-ubuntu-mem-oom-main
      type: evidenced_by
      evidence: src-alert-ubuntu-mem-oom
    - to: reports/ubuntu-fault-mem-oom
      type: summarized_in
      evidence: src-alert-ubuntu-mem-oom
---
# alert-ubuntu-mem-oom Ubuntu 内存耗尽触发 OOM killer 杀掉数据库进程

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-mem-oom |
| 对象 | ubuntu-node-03 |
| 级别 | P1 |
| 首次时间 | 2026-12-25T10:05:00Z |
| 末次时间 | 2026-12-25T10:19:00Z |
| 现象 | Available memory 降至 42 MiB，内核 OOM killer 终止 postgresql 主进程，业务返回 503 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
