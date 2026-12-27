---
type: alert
title: alert-ubuntu-cpu-load Ubuntu 高 load average：失控计算进程占满单核
description: "P1 告警，对象 ubuntu-node-01，首次时间 2026-12-25T08:10:00Z，末次时间 2026-12-25T08:28:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T08:10:00Z"
sources:
  - id: src-alert-ubuntu-cpu-load
    resource: alert-ubuntu-cpu-load
    title: Ubuntu RCA 演练样本 alert-ubuntu-cpu-load
graph:
  edges:
    - to: assets/ubuntu-node-01
      type: affects
      evidence: src-alert-ubuntu-cpu-load
    - to: logs/log-ubuntu-cpu-load-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-cpu-load
    - to: logs/log-ubuntu-cpu-load-main
      type: evidenced_by
      evidence: src-alert-ubuntu-cpu-load
    - to: reports/ubuntu-fault-cpu-load
      type: summarized_in
      evidence: src-alert-ubuntu-cpu-load
---
# alert-ubuntu-cpu-load Ubuntu 高 load average：失控计算进程占满单核

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-cpu-load |
| 对象 | ubuntu-node-01 |
| 级别 | P1 |
| 首次时间 | 2026-12-25T08:10:00Z |
| 末次时间 | 2026-12-25T08:28:00Z |
| 现象 | 1 分钟 load average 由 0.42 升至 4.80，SSH 与业务接口响应延迟升高 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
