---
type: log
title: kernel 日志片段（支持证据）
description: "与 2026-12-25T11:03:00Z-2026-12-25T11:22:00Z UTC 故障窗重叠的 kernel 日志"
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T11:03:00Z"
sources:
  - id: src-log-ubuntu-mem-swap-main
    resource: log-ubuntu-mem-swap-main
    title: Ubuntu RCA 演练样本 log-ubuntu-mem-swap-main
graph:
  edges:
    - to: assets/ubuntu-node-04
      type: observed_in
      evidence: src-log-ubuntu-mem-swap-main
    - to: reports/ubuntu-fault-mem-swap
      type: summarized_in
      evidence: src-log-ubuntu-mem-swap-main
---
# kernel 日志片段（支持证据）

# log-ubuntu-mem-swap-main（支持证据）

```text
2026-12-25T11:07:31Z ubuntu-node-04 kernel: [41202.115] node0: page allocation stalls for 1842ms, order:1, mode:0x14000c0(GFP_KERNEL)
2026-12-25T11:07:32Z ubuntu-node-04 kernel: [41203.220] kswapd0: 98% CPU, pagecache 112MB, free 18MB
2026-12-25T11:07:33Z ubuntu-node-04 app[3184]: WARN request latency p99=2400ms (swap thrashing suspected)
```
