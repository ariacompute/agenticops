---
type: alert
title: alert-ubuntu-disk-full Ubuntu 根分区写满：nginx 访问日志未轮转
description: "P1 告警，对象 ubuntu-node-05，首次时间 2026-12-25T12:01:00Z，末次时间 2026-12-25T12:25:00Z"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T12:01:00Z"
sources:
  - id: src-alert-ubuntu-disk-full
    resource: alert-ubuntu-disk-full
    title: Ubuntu RCA 演练样本 alert-ubuntu-disk-full
graph:
  edges:
    - to: assets/ubuntu-node-05
      type: affects
      evidence: src-alert-ubuntu-disk-full
    - to: logs/log-ubuntu-disk-full-counter
      type: evidenced_by
      evidence: src-alert-ubuntu-disk-full
    - to: logs/log-ubuntu-disk-full-main
      type: evidenced_by
      evidence: src-alert-ubuntu-disk-full
    - to: reports/ubuntu-fault-disk-full
      type: summarized_in
      evidence: src-alert-ubuntu-disk-full
---
# alert-ubuntu-disk-full Ubuntu 根分区写满：nginx 访问日志未轮转

| 字段 | 值 |
| --- | --- |
| 告警 id | alert-ubuntu-disk-full |
| 对象 | ubuntu-node-05 |
| 级别 | P1 |
| 首次时间 | 2026-12-25T12:01:00Z |
| 末次时间 | 2026-12-25T12:25:00Z |
| 现象 | / 分区使用率 100%，nginx 返回 500，应用写入失败 |

值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。
