#!/usr/bin/env python3
"""Generate the static Ubuntu RCA knowledge bundle and A2A cases from catalog.json.

The catalog is the single source of truth for both the offline/seedable corpus
(demo/agentmem-bundle) and the executable cases (ubuntu-rca/cases). All generated
files are deterministic and idempotent; --check validates consistency and the
graph ontology without writing anything.
"""

import argparse
import json
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HERE = Path(__file__).resolve().parent
CATALOG = HERE / "catalog.json"
BUNDLE = ROOT / "demo" / "agentmem-bundle"
CASES = HERE / "cases"

NODE_TYPES = {
    "ontology-schema", "alert", "asset", "metric", "log", "runbook", "report",
    "switch", "rack", "server", "service",
}
EDGE_TYPES = {
    "affects": ({"alert"}, {"asset"}),
    "observed_in": ({"metric", "log"}, {"asset"}),
    "evidenced_by": ({"alert"}, {"log"}),
    "governed_by": ({"asset"}, {"runbook"}),
    "derived_from": ({"metric"}, {"metric"}),
    "summarized_in": ({"alert", "metric", "log"}, {"report"}),
    "uplinks_to": ({"switch"}, {"switch"}),
    "connected_to": ({"switch"}, {"server"}),
    "mounted_in": ({"server"}, {"rack"}),
    "hosts": ({"server"}, {"service"}),
    "depends_on": ({"service"}, {"service"}),
}
SKILLS = {"fault-scoping", "joint-diagnosis", "report-draft", "knowledge-qa"}
READ_TOOLS = [
    "search_terms", "graph_retrieve", "read_knowledge", "query",
    "neighbors", "path", "check_answerable",
]

PROMPT_TEMPLATE = (
    "请按 {skill} 技能对 Ubuntu 服务器系统问题进行根因分析。"
    "目标节点：{asset_id}；告警：{alert_id}（{first} 至 {last} UTC）；现象：{title}。"
    "已入库的取证数据包括指标 {metric_ref}、日志 {support_log_id} 与反证日志 {counter_log_id}"
    "（可能还有 {extra_log_ids}）。请仅通过 AgentMem 只读 MCP 工具取证，"
    "检查支持证据与反证，禁止仅凭相关性下根因结论，不得执行任何写操作或生产变更。"
    "按技能输出契约返回 JSON，包含 conclusion、reasoning_chain、evidence、confidence、"
    "confidence_factors、low_confidence、missing_data、citations 与 recommended_next_step，"
    "并固定 ai_generated=true、requires_human_confirm=true；知识引用写成 concept_id@version#content_hash。"
)


def frontmatter(fields):
    """Render a minimal deterministic YAML front matter block."""
    lines = ["---"]
    for key, value in fields.items():
        if isinstance(value, str):
            lines.append(f"{key}: {yaml_str(value)}")
        elif isinstance(value, list):
            if not value:
                lines.append(f"{key}: []")
            elif all(isinstance(x, str) for x in value):
                lines.append(f"{key}: [{', '.join(yaml_str(x) for x in value)}]")
            else:
                lines.append(f"{key}:")
                for item in value:
                    parts = yaml_map(item)
                    lines.append("  - " + parts[0])
                    lines.extend("    " + sub for sub in parts[1:])
        elif isinstance(value, dict):
            lines.append(f"{key}:")
            for k, v in value.items():
                if isinstance(v, dict):
                    lines.append(f"  {k}:")
                    for sk, sv in v.items():
                        if isinstance(sv, dict):
                            lines.append(f"    {sk}:")
                            for tk, tv in sv.items():
                                lines.append(f"      {tk}: {yaml_str(tv)}")
                        else:
                            lines.append(f"    {sk}: {yaml_str(sv)}")
                elif isinstance(v, list):
                    lines.append(f"  {k}:")
                    for item in v:
                        parts = yaml_map(item)
                        lines.append("    - " + parts[0])
                        lines.extend("      " + sub for sub in parts[1:])
                else:
                    lines.append(f"  {k}: {yaml_str(v)}")
        else:
            lines.append(f"{key}: {yaml_str(str(value))}")
    lines.append("---")
    return "\n".join(lines) + "\n"


def yaml_str(value):
    text = str(value)
    if any(ch in text for ch in ":#{}[]&*!|>'\"%@`,") or text.strip() != text or text in {"true", "false", "null", "yes", "no"}:
        return json.dumps(text, ensure_ascii=False)
    return text


def yaml_map(mapping):
    return [f"{key}: {yaml_str(val)}" for key, val in mapping.items()]


def doc(node_type, title, description, ref, body, edges, at):
    fields = {
        "type": node_type,
        "title": title,
        "description": description,
        "visibility": "public",
        "verified": [{"by": "human:ops-oncall", "at": at}],
        "sources": [{"id": f"src-{ref}", "resource": ref, "title": f"Ubuntu RCA 演练样本 {ref}"}],
    }
    if edges:
        fields["graph"] = {"edges": [{"to": e[1], "type": e[0], "evidence": f"src-{ref}"} for e in edges]}
    return frontmatter(fields) + "# " + title + "\n\n" + body.strip() + "\n"


def table(headers, rows):
    out = ["| " + " | ".join(headers) + " |", "| " + " | ".join(["---"] * len(headers)) + " |"]
    for row in rows:
        out.append("| " + " | ".join(str(c) for c in row) + " |")
    return "\n".join(out)


def short(scenario_id):
    return scenario_id[len("ubuntu-"):] if scenario_id.startswith("ubuntu-") else scenario_id


def node_paths(s):
    """Return the OKF node path for every node generated for a scenario."""
    tag = "ubuntu-" + short(s["id"])
    return {
        "alert": "alerts/" + s["alert"]["id"],
        "asset": "assets/" + s["asset"]["id"],
        "metric_fault": f"metrics/{tag}-fault",
        "metric_baseline": f"metrics/{tag}-baseline",
        "logs": ["logs/" + entry["id"] for entry in s["logs"]],
        "runbook": s["runbook"]["id"],
        "report": s["report"]["id"],
    }


def scenario_files(s):
    p = node_paths(s)
    a, asset, m = s["alert"], s["asset"], s["metric"]
    at = a["first"]
    edges = {
        "alert": [("affects", p["asset"]), ("summarized_in", p["report"])],
        "asset": [("governed_by", p["runbook"])],
        "metric_fault": [("derived_from", p["metric_baseline"]), ("observed_in", p["asset"]), ("summarized_in", p["report"])],
        "metric_baseline": [],
        "runbook": [],
        "report": [],
    }
    for log in s["logs"]:
        path = "logs/" + log["id"]
        edges["alert"].append(("evidenced_by", path))
        edges.setdefault(path, [("observed_in", p["asset"]), ("summarized_in", p["report"])])
    edges["alert"] = sorted(set(edges["alert"]))
    files = {}

    files[p["alert"]] = doc(
        "alert", f"{a['id']} {s['title']}",
        f"{a['severity']} 告警，对象 {a['object']}，首次时间 {a['first']}，末次时间 {a['last']}",
        a["id"],
        table(["字段", "值"], [
            ["告警 id", a["id"]], ["对象", a["object"]], ["级别", a["severity"]],
            ["首次时间", a["first"]], ["末次时间", a["last"]], ["现象", a["symptom"]],
        ]) + "\n\n值班台记录：本告警由 Ubuntu 故障模拟靶机复现，供根因分析用例取证使用。",
        edges["alert"], at,
    )

    files[p["asset"]] = doc(
        "asset", f"{asset['id']} 资产档案",
        "Ubuntu 节点资产档案、责任人及上下游依赖", p["asset"],
        table(["字段", "值"], [
            ["所属系统", asset["system"]], ["节点", asset["id"]],
            ["责任人", asset["owner"]], ["上游依赖", ", ".join(asset["upstream"])],
            ["下游依赖", ", ".join(asset["downstream"])], ["规格/配置", asset["spec"]],
        ]),
        edges["asset"], at,
    )

    files[p["metric_fault"]] = doc(
        "metric", f"{m['name']}（故障窗）",
        f"{a['first']}-{a['last']} UTC，每 {m['interval']} 采样，单位 {m['unit']}",
        m["id"],
        f"# {m['id']}\n\n" + table(["时间点 (UTC)", "值", "单位", "采样间隔"],
                                   [[t, v, m["unit"], m["interval"]] for t, v in m["fault"]])
        + "\n\n" + m["note"],
        edges["metric_fault"], at,
    )

    files[p["metric_baseline"]] = doc(
        "metric", f"{m['name']}（基线窗）",
        f"故障前基线窗采样，每 {m['interval']} 采样，单位 {m['unit']}",
        p["metric_baseline"],
        table(["时间点 (UTC)", "值", "单位", "采样间隔"],
              [[t, v, m["unit"], m["interval"]] for t, v in m["baseline"]])
        + "\n\n基线窗用于计算故障窗相对偏移，不得用其他时间段顶替。",
        edges["metric_baseline"], at,
    )

    for log in s["logs"]:
        path = "logs/" + log["id"]
        role = "支持证据" if log["role"] == "support" else "反证"
        files[path] = doc(
            "log", f"{log['component']} 日志片段（{role}）",
            f"与 {a['first']}-{a['last']} UTC 故障窗重叠的 {log['component']} 日志",
            log["id"],
            f"# {log['id']}（{role}）\n\n```text\n" + "\n".join(log["lines"]) + "\n```",
            edges[path], at,
        )

    rb = s["runbook"]
    files[p["runbook"]] = doc(
        "runbook", rb["title"], "Ubuntu 系统问题取证与处置条款",
        p["runbook"],
        "\n".join(f"{i}. {rule}" for i, rule in enumerate(rb["rules"], 1)),
        edges["runbook"], at,
    )

    rp = s["report"]
    files[p["report"]] = doc(
        "report", f"{s['title']} 故障时间线草稿", "待复核故障报告草稿",
        p["report"],
        table(["时间 (UTC)", "事件"], [[line.split(" ", 1)[0], line.split(" ", 1)[1]] for line in rp["timeline"]])
        + "\n\nai_generated: true；requires_human_confirm: true。",
        edges["report"], at,
    )
    return files


def scenario_case(s):
    p = node_paths(s)
    m = s["metric"]
    support = [entry["id"] for entry in s["logs"] if entry["role"] == "support"]
    counter = [entry["id"] for entry in s["logs"] if entry["role"] == "counter"]
    extra = [x for x in support[1:]] + [x["id"] for x in s["logs"] if x["role"] not in {"support", "counter"}]
    params = {
        "skill": s["skill"], "asset_id": s["asset"]["id"], "alert_id": s["alert"]["id"],
        "first": s["alert"]["first"], "last": s["alert"]["last"], "title": s["title"],
        "metric_ref": m["id"], "support_log_id": support[0],
        "counter_log_id": counter[0] if counter else "无",
        "extra_log_ids": ", ".join(extra) if extra else "无",
    }
    prompt = PROMPT_TEMPLATE.format(**params)
    return {
        "id": s["id"],
        "category": s["category"],
        "skill": s["skill"],
        "title": s["title"],
        "inject": s["inject"],
        "prompt_template": PROMPT_TEMPLATE,
        "prompt_params": params,
        "request": {
            "jsonrpc": "2.0",
            "id": s["id"],
            "method": "message/send",
            "params": {
                "message": {
                    "kind": "message",
                    "role": "user",
                    "messageId": "msg-" + s["id"],
                    "parts": [{"type": "text", "text": prompt}],
                },
                "metadata": {"resourceId": "agenticops-demo-agenttest"},
            },
        },
        "assert": s["assert"],
        "evidence_refs": {
            "alert_id": s["alert"]["id"],
            "metric_ref": m["id"],
            "support_log_ids": support,
            "counter_log_ids": counter,
            "nodes": [k for k in [p["alert"], p["asset"], p["metric_fault"], p["metric_baseline"]] ],
        },
    }


def parse_ontology(path):
    text = path.read_text(encoding="utf-8")
    match = re.search(r"^---\n(.*?)\n---", text, re.S)
    if not match:
        raise ValueError("ontology front matter missing: " + str(path))
    block = match.group(1)
    node_types, edge_types = set(), {}
    section = None
    for line in block.splitlines():
        if line.startswith("  node_types:"):
            section = "node"
        elif line.startswith("  edge_types:"):
            section = "edge"
        elif section == "node" and re.match(r"^    [a-z_-]+:", line):
            node_types.add(line.strip().split(":")[0])
        elif section == "edge" and re.match(r"^    [a-z_-]+:", line):
            key, rest = line.strip().split(":", 1)
            lhs = re.search(r"from: \[([^\]]*)\]", rest)
            rhs = re.search(r"to: \[([^\]]*)\]", rest)
            if lhs and rhs:
                edge_types[key] = (
                    set(x.strip() for x in lhs.group(1).split(",") if x.strip()),
                    set(x.strip() for x in rhs.group(1).split(",") if x.strip()),
                )
    return node_types, edge_types


def parse_frontmatter(text):
    match = re.search(r"^---\n(.*?)\n---", text, re.S)
    if not match:
        return None
    lines = match.group(1).splitlines()
    top, cur_key, cur_list = {}, None, None
    for line in lines:
        if line.startswith("  ") and cur_key is not None:
            m = re.match(r"^  ([a-z_]+):\s*(.*)$", line)
            if m:
                cur_list = [] if not m.group(2) else m.group(2)
                if isinstance(top[cur_key], dict):
                    top[cur_key][m.group(1)] = cur_list
            elif cur_list is not None and isinstance(cur_list, list):
                cur_list.append(line.strip())
        else:
            m = re.match(r"^([a-z_]+):\s*(.*)$", line)
            if m:
                cur_key, cur_list = m.group(1), ([] if not m.group(2) else m.group(2))
                top[cur_key] = cur_list
    return top


def parse_edges(fm):
    """Extract {to, type, evidence} dicts from either compact or expanded YAML edges."""
    graph = fm.get("graph") or {}
    raw = graph.get("edges") or [] if isinstance(graph, dict) else []
    items = []
    current = None
    for line in raw:
        if isinstance(line, dict):
            items.append(line)
            continue
        if line.startswith("- "):
            if current:
                items.append(current)
            current = {}
            line = line[2:]
        if current is None:
            continue
        if ":" in line:
            key, val = line.split(":", 1)
            current[key.strip()] = val.strip()
    if current:
        items.append(current)
    return items


def validate_bundle(bundle_dir, node_types, edge_types):
    errors = []
    docs = {}
    for path in sorted(bundle_dir.rglob("*.md")):
        if path.name == "ontology.md":
            continue
        rel = path.relative_to(bundle_dir).as_posix()[:-3]
        text = path.read_text(encoding="utf-8")
        fm = parse_frontmatter(text)
        if not fm or not fm.get("type"):
            errors.append(f"{rel}: missing frontmatter type")
            continue
        docs[rel] = (fm, text)
        if fm["type"] not in node_types:
            errors.append(f"{rel}: unknown node type {fm['type']}")
    for rel, (fm, _) in docs.items():
        for edge in parse_edges(fm):
            target, etype = edge.get("to"), edge.get("type")
            if not target or not etype:
                errors.append(f"{rel}: malformed edge {edge!r}")
                continue
            if target not in docs:
                errors.append(f"{rel}: dangling edge target {target}")
                continue
            if etype not in edge_types:
                errors.append(f"{rel}: unknown edge type {etype}")
                continue
            src_type, dst_type = edge_types[etype]
            if fm["type"] not in src_type or docs[target][0]["type"] not in dst_type:
                errors.append(f"{rel}: edge {etype} invalid from {fm['type']} to {docs[target][0]['type']}")
    if not docs:
        errors.append("empty knowledge bundle")
    return errors, docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--check", action="store_true", help="validate generated files and ontology without writing")
    ap.add_argument("--clean", action="store_true", help="remove generated ubuntu-static nodes and cases")
    args = ap.parse_args()

    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    scenarios = catalog["scenarios"]
    ids = [s["id"] for s in scenarios]
    if len(ids) != len(set(ids)):
        raise SystemExit("duplicate scenario ids in catalog.json")
    for s in scenarios:
        if s["skill"] not in SKILLS:
            raise SystemExit(f"{s['id']}: unknown skill {s['skill']}")
        if s["category"] not in catalog["categories"]:
            raise SystemExit(f"{s['id']}: unknown category {s['category']}")
        for key in ("conclusion_keywords", "evidence_refs", "counter_refs"):
            if not s["assert"].get(key):
                raise SystemExit(f"{s['id']}: assert.{key} must not be empty")
        if not s["inject"].get("command") or not s["inject"].get("cleanup"):
            raise SystemExit(f"{s['id']}: inject command/cleanup required")

    node_types, edge_types = parse_ontology(BUNDLE / "ontology.md")
    if node_types != NODE_TYPES or set(edge_types) != set(EDGE_TYPES):
        raise SystemExit("ontology drift: please update generate.py NODE_TYPES/EDGE_TYPES")

    wanted_docs, wanted_cases = {}, {}
    for s in scenarios:
        wanted_docs.update(scenario_files(s))
        wanted_cases[s["id"] + ".json"] = json.dumps(scenario_case(s), ensure_ascii=False, indent=2) + "\n"

    if args.clean:
        removed = 0
        for rel in wanted_docs:
            path = BUNDLE / (rel + ".md")
            if path.exists():
                path.unlink()
                removed += 1
        for name in wanted_cases:
            path = CASES / name
            if path.exists():
                path.unlink()
        print(f"removed {removed} generated knowledge nodes and {len(wanted_cases)} case files")
        return 0

    errors, _ = validate_bundle(BUNDLE, node_types, edge_types)
    if args.check:
        for rel, expected in wanted_docs.items():
            path = BUNDLE / (rel + ".md")
            if not path.exists():
                errors.append(f"missing generated node: {rel}.md")
            elif path.read_text(encoding="utf-8") != expected:
                errors.append(f"stale generated node: {rel}.md (run generate.py)")
        for name, expected in wanted_cases.items():
            path = CASES / name
            if not path.exists():
                errors.append(f"missing case: {name}")
            elif path.read_text(encoding="utf-8") != expected:
                errors.append(f"stale case: {name} (run generate.py)")
        if errors:
            print("\n".join("ERROR: " + e for e in errors), file=sys.stderr)
            return 1
        print(f"OK: {len(scenarios)} scenarios, {len(wanted_docs)} static nodes, {len(wanted_cases)} cases, ontology valid")
        return 0

    for rel, content in wanted_docs.items():
        path = BUNDLE / (rel + ".md")
        path.parent.mkdir(parents=True, exist_ok=True)
        if not path.exists() or path.read_text(encoding="utf-8") != content:
            path.write_text(content, encoding="utf-8")
    CASES.mkdir(parents=True, exist_ok=True)
    for name, content in wanted_cases.items():
        path = CASES / name
        if not path.exists() or path.read_text(encoding="utf-8") != content:
            path.write_text(content, encoding="utf-8")
    print(f"generated {len(wanted_docs)} static nodes and {len(wanted_cases)} cases from {len(scenarios)} scenarios")
    errors, _ = validate_bundle(BUNDLE, node_types, edge_types)
    if errors:
        print("\n".join("ERROR: " + e for e in errors), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
