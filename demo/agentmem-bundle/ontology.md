---
type: ontology-schema
graph_schema:
  node_types:
    ontology-schema: {description: 图谱本体声明}
    alert: {description: 已入库告警}
    asset: {description: 资产档案与上下游依赖}
    metric: {description: 故障窗与基线窗指标采样}
    log: {description: 与故障窗重叠的日志片段}
    runbook: {description: 处置规范与运维知识条款}
    report: {description: 故障与巡检报告时间线}
  edge_types:
    affects: {from: [alert], to: [asset]}
    observed_in: {from: [metric, log], to: [asset]}
    evidenced_by: {from: [alert], to: [log]}
    governed_by: {from: [asset], to: [runbook]}
    derived_from: {from: [metric], to: [metric]}
    summarized_in: {from: [alert, metric, log], to: [report]}
---
# AgenticOps 运维本体

由 `deploy-demos.sh` 播种的演示本体，包含 db-primary 连接池演示场景与
`ubuntu-rca/generate.py` 生成的 Ubuntu 系统问题静态基线，供 fault-scoping、
joint-diagnosis、knowledge-qa、report-draft 四个技能做只读取证与引用。
