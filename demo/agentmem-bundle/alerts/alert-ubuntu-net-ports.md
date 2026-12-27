---
type: alert
title: alert-ubuntu-net-ports Ubuntu 瞬态端口耗尽导致出站连接失败
description: "P1 告警，对象 ubuntu-node-08，首次时间 2026-12-25T15:02:00Z，末次时间 2026-12-25T15:20:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T15:02:00Z"
sources:
  - id: src-alert-ubuntu-net-ports
    resource: alert-ubuntu-net-ports
    title: Ubuntu RCA 演练样本 alert-ubuntu-net-ports
graph:
  edges:
    - to: assets/ubuntu-node-08
      type: affects
      evidence: src-alert-ubuntu-net-ports
    - to: logs/log-ubuntu-net-ports-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-net-ports
    - to: logs/log-ubuntu-net-ports-main
      type: evidenced_by
      evidence: src-alert-ubuntu-net-ports
    - to: reports/ubuntu-fault-net-ports
      type: summarized_in
      evidence: src-alert-ubuntu-net-ports
---
# alert-ubuntu-net-ports Ubuntu 瞬态端口耗尽导致出站连接失败

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-net-ports |
| 对象 | ubuntu-node-08 |
| 级别 | P1 |
| 首次时间 | 2026-12-25T15:02:00Z |
| 末次时间 | 2026-12-25T15:20:00Z |
| 现象 | 出站 HTTPS 连接报 Cannot assign requested address，TIME_WAIT 达 28200 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
