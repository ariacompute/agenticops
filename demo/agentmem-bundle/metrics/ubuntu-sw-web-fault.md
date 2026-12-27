---
type: metric
title: nginx_502_rate（故障窗）
description: "2026-12-25T19:03:00Z-2026-12-25T19:18:00Z UTC，每 1m 采样，单位 %"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T19:03:00Z"
sources:
  - id: "src-http_502@2026-12-25T19:03Z"
    resource: "http_502@2026-12-25T19:03Z"
    title: "Ubuntu RCA 演练样本 http_502@2026-12-25T19:03Z"
graph:
  edges:
    - to: metrics/ubuntu-sw-web-baseline
      type: derived_from
      evidence: "src-http_502@2026-12-25T19:03Z"
    - to: assets/ubuntu-node-12
      type: observed_in
      evidence: "src-http_502@2026-12-25T19:03Z"
    - to: reports/ubuntu-fault-sw-web
      type: summarized_in
      evidence: "src-http_502@2026-12-25T19:03Z"
---
# nginx_502_rate（故障窗）

# http_502@2026-12-25T19:03Z

| 时间点 (UTC) | 值 | 单位 | 采样间隔 |
| --- | --- | --- | --- |
| 19:03 | 7.4 | % | 1m |
| 19:07 | 23.1 | % | 1m |
| 19:15 | 21.8 | % | 1m |

同期 upstream_response_time P95 由 0.12s 升至 5.02s，恰好触及 proxy_read_timeout
