---
type: alert
title: alert-ubuntu-io-iowait Ubuntu 高 iowait 磁盘饱和导致业务超时
description: "P2 告警，对象 ubuntu-node-07，首次时间 2026-12-25T14:06:00Z，末次时间 2026-12-25T14:27:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T14:06:00Z"
sources:
  - id: src-alert-ubuntu-io-iowait
    resource: alert-ubuntu-io-iowait
    title: Ubuntu RCA 演练样本 alert-ubuntu-io-iowait
graph:
  edges:
    - to: assets/ubuntu-node-07
      type: affects
      evidence: src-alert-ubuntu-io-iowait
    - to: logs/log-ubuntu-io-iowait-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-io-iowait
    - to: logs/log-ubuntu-io-iowait-main
      type: evidenced_by
      evidence: src-alert-ubuntu-io-iowait
    - to: reports/ubuntu-fault-io-iowait
      type: summarized_in
      evidence: src-alert-ubuntu-io-iowait
---
# alert-ubuntu-io-iowait Ubuntu 高 iowait 磁盘饱和导致业务超时

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-io-iowait |
| 对象 | ubuntu-node-07 |
| 级别 | P2 |
| 首次时间 | 2026-12-25T14:06:00Z |
| 末次时间 | 2026-12-25T14:27:00Z |
| 现象 | %iowait 由 0.4% 升至 68%，D 状态进程 14 个，接口超时率 12% |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
