---
type: report
title: Ubuntu inode 耗尽而磁盘空间尚余 故障时间线草稿
description: 待复核故障报告草稿
visibility: public
verified:
  - by: "human:ops-oncall"
    at: "2026-12-25T13:04:00Z"
sources:
  - id: src-reports/ubuntu-fault-disk-inode
    resource: reports/ubuntu-fault-disk-inode
    title: Ubuntu RCA 演练样本 reports/ubuntu-fault-disk-inode
---
# Ubuntu inode 耗尽而磁盘空间尚余 故障时间线草稿

| 时间 (UTC) | 事件 |
| --- | --- |
| 12:59-13:03 | UTC inode 基线 18%-22%，空间使用率 44% |
| 13:04 | UTC 批处理开始产生大量小文件，inode 升至 64% |
| 13:12 | UTC inode 512/512，应用报 Errno 28，但空间仍余 272 MiB |
| 13:18 | UTC 形成待审批的临时文件清理建议 |

ai_generated: true；requires_human_confirm: true。
