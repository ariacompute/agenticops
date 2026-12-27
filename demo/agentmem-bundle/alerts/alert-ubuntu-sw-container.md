---
type: alert
title: alert-ubuntu-sw-container Ubuntu 容器内进程 OOMKilled 与反复重启
description: "P1 告警，对象 ubuntu-node-13，首次时间 2026-12-25T20:01:00Z，末次时间 2026-12-25T20:16:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T20:01:00Z"
sources:
  - id: src-alert-ubuntu-sw-container
    resource: alert-ubuntu-sw-container
    title: Ubuntu RCA 演练样本 alert-ubuntu-sw-container
graph:
  edges:
    - to: assets/ubuntu-node-13
      type: affects
      evidence: src-alert-ubuntu-sw-container
    - to: logs/log-ubuntu-sw-container-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-container
    - to: logs/log-ubuntu-sw-container-main
      type: evidenced_by
      evidence: src-alert-ubuntu-sw-container
    - to: reports/ubuntu-fault-sw-container
      type: summarized_in
      evidence: src-alert-ubuntu-sw-container
---
# alert-ubuntu-sw-container Ubuntu 容器内进程 OOMKilled 与反复重启

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-sw-container |
| 对象 | ubuntu-node-13 |
| 级别 | P1 |
| 首次时间 | 2026-12-25T20:01:00Z |
| 末次时间 | 2026-12-25T20:16:00Z |
| 现象 | 业务容器 15 分钟内 OOMKilled 4 次，状态反复 Restarting (137) |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
