---
type: alert
title: alert-ubuntu-sys-systemd Ubuntu systemd 服务反复重启（start-limit hit）
description: "P2 告警，对象 ubuntu-node-09，首次时间 2026-12-25T16:01:00Z，末次时间 2026-12-25T16:15:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T16:01:00Z"
sources:
  - id: src-alert-ubuntu-sys-systemd
    resource: alert-ubuntu-sys-systemd
    title: Ubuntu RCA 演练样本 alert-ubuntu-sys-systemd
graph:
  edges:
    - to: assets/ubuntu-node-09
      type: affects
      evidence: src-alert-ubuntu-sys-systemd
    - to: logs/log-ubuntu-sys-systemd-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-sys-systemd
    - to: logs/log-ubuntu-sys-systemd-main
      type: evidenced_by
      evidence: src-alert-ubuntu-sys-systemd
    - to: reports/ubuntu-fault-sys-systemd
      type: summarized_in
      evidence: src-alert-ubuntu-sys-systemd
---
# alert-ubuntu-sys-systemd Ubuntu systemd 服务反复重启（start-limit hit）

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-sys-systemd |
| 对象 | ubuntu-node-09 |
| 级别 | P2 |
| 首次时间 | 2026-12-25T16:01:00Z |
| 末次时间 | 2026-12-25T16:15:00Z |
| 现象 | orders-api.service 10 秒内重启 5 次后进入 failed (start-limit hit)，端口 8080 无监听 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
