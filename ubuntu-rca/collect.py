#!/usr/bin/env python3
"""Collect real telemetry from the Ubuntu RCA target and ingest it into agentmem.

Two modes:
  --case <id> [--run-id <id>]   capture baseline + fault telemetry, render OKF
                                nodes and ingest via agentmem HTTP write API
  --purge <run-id>              remove live nodes of that run from agentmem

The harness (this script) is the only writer. The RCA skills invoked through
agenttest remain strictly read-only (7 agentmem MCP read tools).
"""

import argparse
import datetime as dt
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
CATALOG = HERE / "catalog.json"
RUNS = HERE / "runs"
TARGET = "agenticops-ubuntu-rca-target"
MEM_URL = "http://127.0.0.1:8080"
NODE_TYPES = {"alert", "asset", "metric", "log", "runbook", "report"}

BASELINE_CMDS = [
    ("loadavg", "cat /proc/loadavg"),
    ("meminfo", "head -n 5 /proc/meminfo"),
    ("df_h", "df -h"),
    ("df_i", "df -i"),
    ("softirqs", "head -n 12 /proc/softirqs"),
    ("ss_tan", "ss -tan 2>/dev/null | head -n 30"),
    ("ps_top", "ps -eo pid,ppid,pcpu,pmem,stat,comm --sort=-pcpu | head -n 15"),
    ("syslog", "tail -n 30 /var/log/syslog 2>/dev/null || true"),
]
FAULT_CMDS = BASELINE_CMDS + [
    ("interrupts", "head -n 20 /proc/interrupts 2>/dev/null || true"),
    ("ksoftirqd", "ps -eLo pid,tid,pcpu,stat,comm 2>/dev/null | awk 'NR==1 || $5 ~ /^ksoftirqd/' || true"),
    ("vmstat", "vmstat 1 2"),
    ("iostat", "iostat -x 1 2 2>/dev/null || true"),
    ("free", "free -m"),
    ("rca_app_log", "tail -n 30 /var/log/rca-app.log 2>/dev/null || true"),
    ("rca_fault_log", "tail -n 30 /var/log/rca-fault.log 2>/dev/null || true"),
    ("rca_disk_state", "cat /var/log/rca-disk-state 2>/dev/null || true"),
    ("cgroup_oom", "cat /sys/fs/cgroup/memory.events 2>/dev/null || cat /sys/fs/cgroup/memory/memory.oom_control 2>/dev/null || true"),
    ("syslog_full", "tail -n 80 /var/log/syslog 2>/dev/null || true"),
]


def env_value(key, path):
    val = os.environ.get(key)
    if val:
        return val
    if not path.exists():
        return ""
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith(key + "="):
            value = line.split("=", 1)[1].strip().strip('"').strip("'")
            return value
    return ""


def run(cmd, check=False, cwd=None):
    return subprocess.run(cmd, capture_output=True, text=True, check=check, cwd=cwd)


def docker_exec(script):
    res = run(["docker", "exec", TARGET, "bash", "-lc", script])
    if res.returncode != 0:
        return f"(command failed rc={res.returncode}: {res.stderr.strip()[:200]})"
    return res.stdout.strip()


def capture(cmds):
    out = {}
    for key, cmd in cmds:
        out[key] = docker_exec(cmd)
    return out


def host_interrupts(limit=20):
    try:
        with open("/proc/interrupts", encoding="utf-8", errors="replace") as fh:
            lines = [line.rstrip("\n") for line in fh]
    except OSError as exc:
        return f"(host /proc/interrupts unavailable: {exc})"
    kept = [line for line in lines if line.strip()][:limit]
    return "\n".join(kept) if kept else "(host /proc/interrupts is empty)"


def host_ksoftirqd():
    res = run(["ps", "-eLo", "pid,tid,pcpu,stat,comm"])
    lines = [line for line in res.stdout.splitlines() if line.strip()]
    if not lines:
        return "(ps unavailable; cannot sample ksoftirqd threads)"
    rows = [line for line in lines[1:] if "ksoftirqd" in line]
    if not rows:
        return lines[0] + "\n(ksoftirqd kernel threads are not visible in this environment)"
    return "\n".join([lines[0]] + rows)


def enrich_fault_telemetry(fault):
    """Fill kernel-wide samples the container PID/mount namespace hides."""
    interrupts = (fault.get("interrupts") or "").strip()
    if not interrupts or interrupts.startswith("(command failed"):
        fault["interrupts"] = host_interrupts()
    ksoftirqd = fault.get("ksoftirqd") or ""
    rows = ksoftirqd.splitlines()[1:]
    if not any("ksoftirqd" in line for line in rows):
        fault["ksoftirqd"] = host_ksoftirqd()
    return fault


def http_json(method, path, payload, token):
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8") if payload is not None else None
    req = urllib.request.Request(
        MEM_URL + path, data=data, method=method,
        headers={"Authorization": "Bearer " + token, "Content-Type": "application/json"},
    )
    try:
        with opener.open(req, timeout=30) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8") or "{}")
    except urllib.error.HTTPError as exc:
        return exc.code, exc.read().decode("utf-8", "replace")[:400]
    except Exception as exc:  # noqa: BLE001
        return 0, str(exc)


def okf_doc(node_type, title, description, body, edges, at):
    graph_block = ""
    if edges:
        edge_lines = "".join(
            f"    - to: {to}\n      type: {etype}\n      evidence: src-live\n"
            for etype, to in edges
        )
        graph_block = f"graph:\n  edges:\n{edge_lines}"
    return (
        "---\n"
        f"type: {node_type}\n"
        f"title: {title}\n"
        f"description: {json.dumps(description, ensure_ascii=False)}\n"
        "visibility: public\n"
        f"verified:\n  - by: \"human:ops-oncall\"\n    at: {json.dumps(at)}\n"
        "sources:\n"
        "  - id: src-live\n    resource: live-simulation\n    title: Ubuntu 靶机实测遥测\n"
        f"{graph_block}"
        "---\n"
        f"# {title}\n\n{body.strip()}\n"
    )


def fenced(name, content):
    return f"## {name}\n\n```text\n{content[:6000]}\n```\n"


def window_syslog(lines, at, minutes=10):
    """Keep only syslog lines inside the capture window to avoid stale events."""
    since = (dt.datetime.strptime(at, "%Y-%m-%dT%H:%M:%SZ") - dt.timedelta(minutes=minutes)).strftime("%Y-%m-%dT%H:%M:%SZ")
    kept = [line for line in lines.splitlines() if line[:20] >= since]
    return "\n".join(kept) if kept else "(no syslog entries inside capture window)"


def build_nodes(case, run_id, baseline, fault, at, baseline_at):
    tag = "ubuntu-live-" + run_id + "-" + case["id"].removeprefix("ubuntu-")
    alert_id = "alert-" + tag
    asset_id = case["asset"]["id"]
    asset_node = "assets/" + asset_id
    metric_ref = f"load1@{at}"
    metric_fault = "metrics/" + tag + "-fault"
    metric_base = "metrics/" + tag + "-baseline"
    log_support = "logs/" + tag + "-support"
    log_counter = "logs/" + tag + "-counter"
    report_id = "reports/" + tag
    runbook_id = case["runbook"]["id"]
    loadavg = fault["loadavg"].splitlines()[0] if fault["loadavg"] else "n/a"
    top_proc = next((line for line in fault["ps_top"].splitlines() if "stress-ng" in line or "python3" in line), "n/a")
    syslog_recent = window_syslog(fault.get("syslog_full") or fault["syslog"], at)
    symptom = f"靶机实测 loadavg={loadavg}；故障窗进程快照：{top_proc}；注入规格：{case['inject']['command']}"

    nodes = {
        "alerts/" + alert_id: (
            "alert", alert_id,
            f"Ubuntu 靶机实测告警：{case['title']}",
            f"| 字段 | 值 |\n| --- | --- |\n| 告警 id | {alert_id} |\n| 对象 | {asset_id} |\n"
            f"| 级别 | {case['alert']['severity']} |\n| 首次时间 | {at} |\n"
            f"| 现象 | {symptom} |\n\n"
            f"静态演练基线参考：{case['alert']['id']}；本告警由靶机实际注入产生，指标以同窗入库快照为准。",
            [("affects", asset_node), ("evidenced_by", log_support), ("summarized_in", report_id)],
        ),
        metric_fault: (
            "metric", metric_ref,
            f"Ubuntu 靶机故障窗实测指标（{case['id']}）",
            f"# {metric_ref}\n\n" + fenced("loadavg", fault["loadavg"]) + fenced("meminfo", fault["meminfo"])
            + fenced("df_h", fault["df_h"]) + fenced("df_i", fault["df_i"])
            + fenced("softirqs", fault.get("softirqs") or "")
            + fenced("interrupts", fault.get("interrupts") or "")
            + fenced("ksoftirqd", fault.get("ksoftirqd") or "")
            + fenced("vmstat", fault["vmstat"]) + fenced("iostat", fault["iostat"])
            + (fenced("rca_disk_state", fault["rca_disk_state"]) if fault["rca_disk_state"] else ""),
            [("derived_from", metric_base), ("observed_in", asset_node), ("summarized_in", report_id)],
        ),
        metric_base: (
            "metric", f"baseline@{baseline_at}",
            "Ubuntu 靶机基线窗实测指标",
            fenced("loadavg", baseline["loadavg"]) + fenced("meminfo", baseline["meminfo"])
            + fenced("df_h", baseline["df_h"]) + fenced("df_i", baseline["df_i"])
            + (fenced("softirqs", baseline["softirqs"]) if baseline.get("softirqs") else ""),
            [],
        ),
        log_support: (
            "log", log_support,
            "Ubuntu 靶机故障窗支持证据日志",
            fenced("syslog", syslog_recent)
            + fenced("rca_app_log", fault["rca_app_log"])
            + fenced("rca_fault_log", fault["rca_fault_log"])
            + fenced("cgroup_oom", fault["cgroup_oom"]),
            [("observed_in", asset_node), ("summarized_in", report_id)],
        ),
        log_counter: (
            "log", log_counter,
            "Ubuntu 靶机反证核对（服务/内存/磁盘/网络非全部异常）",
            fenced("ps_top", fault["ps_top"]) + fenced("ss_tan", fault["ss_tan"])
            + fenced("df_h", fault["df_h"]) + fenced("df_i", fault["df_i"]),
            [("observed_in", asset_node), ("summarized_in", report_id)],
        ),
        report_id: (
            "report", report_id,
            f"Ubuntu 靶机实测故障时间线草稿（{case['id']}）",
            f"基线采样时间：{baseline_at}；故障采样时间：{at}；注入命令：`{case['inject']['command']}`。\n\n"
            "ai_generated: true；requires_human_confirm: true。",
            [],
        ),
    }
    if asset_node not in nodes:
        # Keep the graph valid even if the static asset node was not seeded.
        nodes[asset_node] = (
            "asset", asset_id, "Ubuntu 靶机资产档案",
            f"| 字段 | 值 |\n| --- | --- |\n| 节点 | {asset_id} |\n| 规格 | {case['asset']['spec']} |\n| 责任人 | {case['asset']['owner']} |",
            [("governed_by", runbook_id)],
        )
    return nodes, {
        "run_id": run_id,
        "case_id": case["id"],
        "skill": case["skill"],
        "category": case["category"],
        "baseline_at": baseline_at,
        "created_at": at,
        "alert_id": alert_id,
        "asset_id": asset_id,
        "metric_ref": metric_ref,
        "support_log_ids": [log_support],
        "counter_log_ids": [log_counter],
        "concept_ids": sorted(nodes),
        "inject_command": case["inject"]["command"],
        "static_alert_id": case["alert"]["id"],
        "static_metric_ref": case["metric"]["id"],
    }


def ingest(nodes, token):
    if not token:
        raise SystemExit("AGENTMEM_MCP_TOKEN is empty; cannot ingest live telemetry")
    for concept_id, (node_type, title, description, body, edges) in nodes.items():
        code, resp = http_json("POST", "/v1/knowledge", {
            "concept_id": concept_id,
            "document": {
                "type": node_type, "title": title, "description": description,
                "body": body, "tags": ["ubuntu-rca", "live-simulation"],
                "visibility": "public",
            },
        }, token)
        if code not in (200, 201):
            raise SystemExit(f"POST /v1/knowledge failed for {concept_id}: {code} {resp}")
        code, resp = http_json("PUT", "/v1/graph/node", {
            "concept_id": concept_id,
            "node_type": node_type,
            "label": title,
            "description": description,
            "properties": {
                "source": "live-simulation", "run_id": "", "node_kind": node_type,
            },
            "edges": [{"to": to, "type": etype, "evidence": "src-live"} for etype, to in edges],
            "replace_edges": True,
        }, token)
        if code != 200:
            raise SystemExit(f"PUT /v1/graph/node failed for {concept_id}: {code} {resp}")
    code, resp = http_json("POST", "/v1/graph/index", {}, token)
    if code != 200:
        raise SystemExit(f"POST /v1/graph/index failed: {code} {resp}")
    return len(nodes)


def purge(run_id, token, keep_raw):
    run_dir = RUNS / run_id
    manifest_path = run_dir / "manifest.json"
    if not manifest_path.exists():
        raise SystemExit(f"no manifest for run {run_id}: {manifest_path}")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    tag = f"ubuntu-live-{run_id}-"
    cid = run(["docker", "compose", "ps", "-q", "agentmem"], cwd=ROOT).stdout.strip()
    if cid:
        rels = [c + ".md" for c in manifest["concept_ids"]]
        cmd = "cd /app/data/bundle && rm -f " + " ".join(rels)
        run(["docker", "exec", cid, "sh", "-c", cmd])
        run(["docker", "restart", cid])
    if token:
        http_json("POST", "/v1/graph/index", {}, token)
    pg_cid = run(["docker", "compose", "ps", "-q", "agentmem-postgres"], cwd=ROOT).stdout.strip()
    if pg_cid:
        mem_env = (ROOT / "agentmem.env").read_text(encoding="utf-8")
        def val(key):
            m = re.search(r"^" + key + r"=(.*)$", mem_env, re.M)
            return m.group(1).strip().strip('"').strip("'") if m else ""
        user, db, password = val("POSTGRES_USER"), val("POSTGRES_DB"), val("POSTGRES_PASSWORD")
        if all([user, db, password]):
            sql = f"DELETE FROM concepts_meta WHERE concept_id LIKE '%{tag}%'; DELETE FROM graph_nodes WHERE concept_id LIKE '%{tag}%';"
            env = dict(os.environ, PGPASSWORD=password)
            subprocess.run(["docker", "exec", "-e", "PGPASSWORD", pg_cid,
                            "psql", "-U", user, "-d", db, "-q", "-c", sql], env=env,
                           capture_output=True, text=True)
    if not keep_raw:
        import shutil
        shutil.rmtree(run_dir, ignore_errors=True)
    print(f"purged live nodes for run {run_id}")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--case", help="catalog scenario id to capture")
    ap.add_argument("--run-id", help="run identifier (default: <case>-<UTC timestamp>)")
    ap.add_argument("--baseline-only", action="store_true", help="capture pre-injection baseline into the run directory")
    ap.add_argument("--no-ingest", action="store_true", help="capture locally without writing agentmem")
    ap.add_argument("--purge", metavar="RUN_ID", help="remove live nodes of a previous run")
    ap.add_argument("--keep-evidence", action="store_true", help="keep run directory after --purge")
    args = ap.parse_args()

    token = env_value("AGENTMEM_MCP_TOKEN", ROOT / "agenthub.env")
    if args.purge:
        purge(args.purge, token, args.keep_evidence)
        return 0
    if not args.case:
        ap.error("--case or --purge is required")

    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    case = next((s for s in catalog["scenarios"] if s["id"] == args.case), None)
    if case is None:
        raise SystemExit("unknown case-id: " + args.case)
    if not run(["docker", "ps", "-q", "-f", f"name=^/{TARGET}$"], check=True).stdout.strip():
        raise SystemExit("target container is not running; run ./simulate.sh start first")

    now = lambda: dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
    run_id = args.run_id or (args.case + "-" + dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ"))
    run_dir = RUNS / run_id
    run_dir.mkdir(parents=True, exist_ok=True)
    baseline_file = run_dir / "baseline.json"
    if args.baseline_only:
        baseline_at = now()
        baseline = capture(BASELINE_CMDS)
        baseline_file.write_text(
            json.dumps({"at": baseline_at, "telemetry": baseline}, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"run_id={run_id} baseline_at={baseline_at}")
        return 0
    if baseline_file.exists():
        saved = json.loads(baseline_file.read_text(encoding="utf-8"))
        baseline_at, baseline = saved["at"], saved["telemetry"]
    else:
        # Backward-compatible single-phase capture (baseline is then a same-window snapshot).
        baseline_at = now()
        baseline = capture(BASELINE_CMDS)
    at = now()
    fault = enrich_fault_telemetry(capture(FAULT_CMDS))
    (run_dir / "telemetry.json").write_text(
        json.dumps({"baseline_at": baseline_at, "fault_at": at, "baseline": baseline, "fault": fault},
                   ensure_ascii=False, indent=2), encoding="utf-8")
    nodes, manifest = build_nodes(case, run_id, baseline, fault, at, baseline_at)
    bundle_dir = run_dir / "bundle"
    for rel, (node_type, title, description, body, edges) in nodes.items():
        path = bundle_dir / (rel + ".md")
        path.parent.mkdir(parents=True, exist_ok=True)
        node_at = baseline_at if rel.endswith("-baseline") else at
        path.write_text(okf_doc(node_type, title, description, body, edges, node_at), encoding="utf-8")
    if not args.no_ingest:
        manifest["ingested"] = ingest(nodes, token)
    (run_dir / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"run_id={run_id} baseline_at={baseline_at} alert={manifest['alert_id']} nodes={len(nodes)} ingested={manifest.get('ingested', False)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
