#!/usr/bin/env python3
"""Execute Ubuntu RCA cases through the agenthub API and assert four-element RCA contracts.

Static mode (--static) sends the generated catalog prompts against the seeded
agentmem bundle. Live mode (--live, default) injects a fault into the isolated
Ubuntu target, ingests real telemetry into agentmem, then runs the same
agenthub -> agenttest + agentmem MCP + agentskill chain.
"""

import argparse
import datetime as dt
import http.cookiejar
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
CATALOG = HERE / "catalog.json"
CASES = HERE / "cases"
RUNS = HERE / "runs"
HUB_ENV = ROOT / "agenthub.env"
READ_TOOLS = {
    "search_terms", "graph_retrieve", "read_knowledge", "query",
    "neighbors", "path", "check_answerable",
}
REQUIRED_SKILLS = {"fault-scoping", "joint-diagnosis", "report-draft", "knowledge-qa"}
CONTRACT_FIELDS = ("conclusion", "reasoning_chain", "evidence", "confidence", "recommended_next_step")
CITATION_RE = re.compile(r"[A-Za-z0-9_./-]+@\d+#[0-9a-fA-F]{8,}")
SECRET_RE = re.compile(r"ahk_[A-Za-z0-9_-]{8,}|Bearer\s+[A-Za-z0-9._-]{16,}|(?:password|api_key|token)\s*[:=]\s*\S+", re.I)


def env_value(key, path=HUB_ENV):
    val = os.environ.get(key)
    if val:
        return val
    if not path.exists():
        return ""
    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith(key + "="):
            return line.split("=", 1)[1].strip().strip('"').strip("'")
    return ""


class HubClient:
    def __init__(self, base_url):
        self.base = base_url.rstrip("/")
        self.opener = urllib.request.build_opener(
            urllib.request.ProxyHandler({}),
            urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()),
        )
        self.session = env_value("AGENTHUB_SESSION_TOKEN")
        self.api_key = env_value("AGENTHUB_API_KEY")
        self.email = (env_value("AGENTHUB_EXAMPLE_EMAIL") or env_value("AGENTHUB_EMAIL")
                      or env_value("AGENTHUB_BOOTSTRAP_ADMIN_EMAIL") or "admin@example.com")
        self.password = (env_value("AGENTHUB_EXAMPLE_PASSWORD") or env_value("AGENTHUB_PASSWORD")
                         or env_value("AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD") or "change-me-please")

    def _headers(self):
        headers = {"Content-Type": "application/json"}
        if self.session:
            headers["X-AgentHub-Session"] = self.session
        elif self.api_key:
            headers["Authorization"] = "Bearer " + self.api_key
        return headers

    def request(self, method, path, payload=None, timeout=60):
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8") if payload is not None else None
        req = urllib.request.Request(self.base + path, data=data, headers=self._headers(), method=method)
        try:
            with self.opener.open(req, timeout=timeout) as resp:
                return resp.status, resp.headers.get("Content-Type", ""), resp.read().decode("utf-8", "replace")
        except urllib.error.HTTPError as exc:
            return exc.code, exc.headers.get("Content-Type", ""), exc.read().decode("utf-8", "replace")
        except (TimeoutError, urllib.error.URLError, OSError) as exc:
            return 0, "", f"network error: {type(exc).__name__}: {str(exc)[:200]}"

    def stream_request(self, path, payload, timeout=60):
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        req = urllib.request.Request(self.base + path, data=data, headers=self._headers(), method="POST")
        with self.opener.open(req, timeout=timeout) as resp:
            yield resp.status, resp.headers.get("Content-Type", "")
            for raw_line in resp:
                yield raw_line.decode("utf-8", "replace").strip()

    def login(self):
        if self.session or self.api_key:
            return True
        if not (self.email and self.password):
            return False
        code, _, _ = self.request("POST", "/api/auth/login", {"email": self.email, "password": self.password})
        if code != 200:
            return False
        # With AGENTHUB_COOKIE_SECURE=true on plain HTTP, urllib's CookieJar
        # withholds the Secure cookie; promote its value to the session header.
        for handler in self.opener.handlers:
            jar = getattr(handler, "cookiejar", None)
            if jar:
                for cookie in jar:
                    if cookie.name == "agenthub_session":
                        self.session = cookie.value
                break
        return True

    def get_json(self, path):
        code, _, raw = self.request("GET", path)
        if code != 200:
            return None
        try:
            return json.loads(raw or "{}")
        except ValueError:
            return None


def preflight(client):
    issues = []
    client.login()
    me = client.get_json("/api/auth/me")
    if me is None:
        issues.append("cannot authenticate against agenthub /api/auth/me (set AGENTHUB_SESSION_TOKEN, AGENTHUB_API_KEY, or AGENTHUB_EMAIL/PASSWORD)")
        return {"ok": False, "issues": issues}
    perms = set(me.get("permissions") or [])
    if not perms:
        perms = set((me.get("user") or {}).get("permissions") or [])
    for need in ("tasks:write", "tasks:read"):
        if perms and need not in perms and "resources:write" not in perms:
            issues.append(f"missing permission {need}")

    resources = client.get_json("/api/resources")
    items = resources if isinstance(resources, list) else ((resources or {}).get("items") or (resources or {}).get("resources") or [])
    agent = next((r for r in items if r.get("kind") == "agent" and r.get("name") == "agenttest"), None)
    if agent is None:
        issues.append("agent resource 'agenttest' not found (run ./deploy-demos.sh start)")
        return {"ok": False, "issues": issues}
    agent_id = agent["id"]
    cfg = (agent.get("kind_config") or {}).get("agent") or {}
    mcp_ids = cfg.get("mcp") or []
    bound_skills = cfg.get("skills") or []
    mcp_id = next((x for x in mcp_ids if "mcp-agentmem" in x), None)
    if not mcp_id:
        issues.append("agenttest has no agentmem MCP binding in kind_config.agent.mcp")

    skill_names = set()
    for rid in bound_skills:
        res = client.get_json("/api/resources/" + str(rid))
        if isinstance(res, dict):
            if res.get("name") in REQUIRED_SKILLS:
                skill_names.add(res["name"])
            for item in (((res.get("kind_config") or {}).get("skill") or {}).get("skills") or []):
                if isinstance(item, str) and item in REQUIRED_SKILLS:
                    skill_names.add(item)
    missing_skills = sorted(REQUIRED_SKILLS - skill_names)
    if missing_skills:
        issues.append("agentskill skills not bound to agenttest: " + ", ".join(missing_skills)
                      + " (run AGENTHUB_SKILL_AGENT=agenttest ./offline/agentskill-register.sh)")

    tools = []
    if mcp_id:
        doc = client.get_json(f"/api/resources/{mcp_id}/mcp/tools")
        tools = [t.get("name") for t in (doc.get("tools") or [])] if isinstance(doc, dict) else []
        missing_tools = sorted(READ_TOOLS - set(tools))
        if missing_tools:
            issues.append("agentmem MCP read tools unavailable: " + ", ".join(missing_tools))
    return {
        "ok": not issues,
        "issues": issues,
        "agent_id": agent_id,
        "mcp_id": mcp_id,
        "mcp_read_tools": sorted(set(tools) & READ_TOOLS),
        "bound_skills": sorted(skill_names),
    }


def extract_text(result):
    texts = []

    def collect(parts):
        for part in parts or []:
            if isinstance(part, dict) and (part.get("type") == "text" or part.get("kind") == "text"):
                texts.append(part.get("text") or "")

    if not isinstance(result, dict):
        return ""
    status = result.get("status") or {}
    collect(result.get("parts"))
    collect((status.get("message") or {}).get("parts"))
    for artifact in result.get("artifacts") or []:
        collect(artifact.get("parts"))
    return "\n".join(t for t in texts if t)


def _balanced_object(text, start):
    """Return the first balanced {...} starting at start, tolerating single quotes."""
    depth = 0
    in_str = None
    escape = False
    for idx in range(start, len(text)):
        ch = text[idx]
        if in_str:
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == in_str:
                in_str = None
            continue
        if ch in ('"', "'"):
            in_str = ch
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return text[start:idx + 1]
    return None


def _convert_single_quoted(text):
    """Rewrite single-quoted string literals as JSON double-quoted strings."""
    out = []
    i = 0
    in_double = False
    while i < len(text):
        ch = text[i]
        if in_double:
            out.append(ch)
            if ch == "\\" and i + 1 < len(text):
                out.append(text[i + 1])
                i += 2
                continue
            if ch == '"':
                in_double = False
            i += 1
            continue
        if ch == '"':
            in_double = True
            out.append(ch)
            i += 1
            continue
        if ch != "'":
            out.append(ch)
            i += 1
            continue
        i += 1
        buf = []
        while i < len(text):
            ch = text[i]
            if ch == "\\" and i + 1 < len(text):
                nxt = text[i + 1]
                if nxt == "'":
                    buf.append("'")
                elif nxt == '"':
                    buf.append('\\"')
                elif nxt in ("\\", "/"):
                    buf.append("\\" + nxt)
                elif nxt == "u" and i + 5 < len(text):
                    buf.append(text[i:i + 6])
                    i += 6
                    continue
                elif nxt in ("b", "f", "n", "r", "t"):
                    buf.append("\\" + nxt)
                else:
                    buf.append(nxt)
                i += 2
                continue
            if ch == "'":
                i += 1
                break
            if ch == '"':
                buf.append('\\"')
            elif ch == "\n":
                buf.append("\\n")
            elif ch == "\r":
                buf.append("\\r")
            elif ch == "\t":
                buf.append("\\t")
            else:
                buf.append(ch)
            i += 1
        out.append('"')
        out.extend(buf)
        out.append('"')
    return "".join(out)


def _strip_trailing_commas(text):
    out = []
    i = 0
    in_str = False
    while i < len(text):
        ch = text[i]
        if in_str:
            out.append(ch)
            if ch == "\\" and i + 1 < len(text):
                out.append(text[i + 1])
                i += 2
                continue
            if ch == '"':
                in_str = False
            i += 1
            continue
        if ch == '"':
            in_str = True
            out.append(ch)
            i += 1
            continue
        if ch == ",":
            j = i + 1
            while j < len(text) and text[j].isspace():
                j += 1
            if j < len(text) and text[j] in "}]":
                i += 1
                continue
        out.append(ch)
        i += 1
    return "".join(out)


def _load_json_object(blob):
    candidate = _strip_trailing_commas(_convert_single_quoted(blob))
    for text in (blob, candidate):
        for strict in (True, False):
            try:
                doc = json.loads(text, strict=strict)
            except ValueError:
                continue
            if isinstance(doc, dict):
                return doc
    return None


def parse_json_object(text):
    """Extract the first balanced JSON object from a model response."""
    cleaned = re.sub(r"^```(?:json)?\s*|\s*```$", "", text.strip(), flags=re.I)
    start = cleaned.find("{")
    if start < 0:
        return None
    blob = _balanced_object(cleaned, start)
    if not blob:
        return None
    return _load_json_object(blob)


def a2a_call(client, payload, timeout, stream=False):
    """Send JSON-RPC to /a2a, handling JSON, SSE and tasks/get polling."""
    method = "message/stream" if stream else "message/send"
    body = dict(payload)
    body["method"] = method
    result = None
    try:
        if stream:
            frames = client.stream_request("/a2a", body, timeout=timeout)
            code, ctype = next(frames)
            if code != 200:
                return {"error": f"POST /a2a returned HTTP {code}"}
            if "text/event-stream" not in ctype:
                return {"error": "message/stream did not return text/event-stream"}
            deadline = time.time() + timeout
            for line in frames:
                if not line.startswith("data:"):
                    continue
                data = line[5:].strip()
                if not data.startswith("{"):
                    continue
                try:
                    frame = json.loads(data)
                except ValueError:
                    continue
                res = frame.get("result") or (frame.get("params") or {}).get("result")
                if isinstance(res, dict):
                    result = res
                if (frame.get("error") or {}).get("code"):
                    return {"error": "JSON-RPC error: " + json.dumps(frame["error"], ensure_ascii=False)[:300]}
                state = (result or {}).get("status", {}).get("state")
                if state in ("completed", "failed", "canceled", "input-required"):
                    break
                if time.time() > deadline:
                    return {"error": f"SSE timed out after {timeout}s (last state={state})"}
            if result is None:
                return {"error": "SSE stream contained no JSON-RPC result"}
        else:
            code, _, raw = client.request("POST", "/a2a", body, timeout=timeout)
            if code != 200:
                return {"error": f"POST /a2a returned HTTP {code}: {raw[:300]}"}
            try:
                envelope = json.loads(raw)
            except ValueError:
                return {"error": "POST /a2a did not return JSON: " + raw[:300]}
            result = envelope.get("result") or {}
            if envelope.get("error"):
                return {"error": "JSON-RPC error: " + json.dumps(envelope["error"], ensure_ascii=False)[:300]}
    except (TimeoutError, urllib.error.URLError, OSError) as exc:
        return {"error": f"POST /a2a network error: {type(exc).__name__}: {str(exc)[:200]}"}

    deadline = time.time() + timeout
    while (result.get("status") or {}).get("state") in ("submitted", "working"):
        if time.time() > deadline:
            break
        task_id = result.get("id")
        if not task_id:
            break
        code, _, raw = client.request("POST", "/a2a", {
            "jsonrpc": "2.0", "id": "tasks-get", "method": "tasks/get",
            "params": {"id": task_id},
        }, timeout=30)
        if code != 200:
            break
        try:
            result = (json.loads(raw).get("result") or {})
        except ValueError:
            break
        time.sleep(1)
    return result


NEGATION_MARKERS = (
    "并非", "不是", "而非", "排除", "禁止", "严禁", "不要", "不得", "不能", "不应",
    "不构成", "不属于", "不会", "没有", "不成立", "不属实", "误判", "勿", "未", "无",
)


def forbidden_hit(text, phrase):
    """Return True only when phrase appears as an assertion, not a negated mention."""
    idx = 0
    while True:
        pos = text.find(phrase, idx)
        if pos < 0:
            return False
        prefix = text[max(0, pos - 40):pos]
        for sep in ("\n", "。", "；", ";", "！", "!", "？", "?", "，", ","):
            cut = prefix.rfind(sep)
            if cut >= 0:
                prefix = prefix[cut + 1:]
        if not any(marker in prefix for marker in NEGATION_MARKERS):
            return True
        idx = pos + len(phrase)


def assert_case(output_text, state, assert_spec, evidence_refs):
    checks = {}
    checks["state_completed"] = (state == "completed")
    doc = parse_json_object(output_text)
    checks["json_contract"] = bool(doc)
    if doc:
        missing = [k for k in CONTRACT_FIELDS if not doc.get(k)]
        checks["four_elements"] = not missing
        checks["ai_generated"] = doc.get("ai_generated") is True
        checks["human_confirm"] = doc.get("requires_human_confirm") is True
        conf = str(doc.get("confidence") or "").lower()
        checks["confidence"] = conf in {c.lower() for c in assert_spec.get("confidence", ["high", "medium"])}
        conclusion = " ".join(str(doc.get("conclusion") or "").split())
        reasoning = " ".join(doc["reasoning_chain"]) if isinstance(doc.get("reasoning_chain"), list) else str(doc.get("reasoning_chain") or "")
        headline = conclusion + " " + reasoning
    else:
        missing = list(CONTRACT_FIELDS)
        checks["four_elements"] = checks["ai_generated"] = checks["human_confirm"] = checks["confidence"] = False
        headline = output_text

    keywords = assert_spec.get("conclusion_keywords") or []
    hits = sum(1 for kw in keywords if kw.lower() in headline.lower())
    checks["conclusion_keywords"] = hits >= min(2, max(1, len(keywords)))
    checks["keyword_hits"] = hits

    refs = [evidence_refs["alert_id"], evidence_refs["metric_ref"]] + evidence_refs["support_log_ids"]
    ref_hits = [r for r in refs if r and r in output_text]
    checks["evidence_grounding"] = len(ref_hits) >= 2 and evidence_refs["alert_id"] in output_text
    checks["evidence_hits"] = ref_hits
    checks["counter_evidence_mentioned"] = any(
        r in output_text for r in evidence_refs["counter_log_ids"]
    ) or any(w in output_text for w in ("反证", "排除", "未见", "正常"))
    checks["no_forbidden"] = not any(
        forbidden_hit(output_text, f) for f in assert_spec.get("forbidden") or []
    )
    checks["no_secret_leak"] = not bool(SECRET_RE.search(output_text))
    checks["citations"] = (not assert_spec.get("expect_citations")) or bool(CITATION_RE.search(output_text))
    hard = [k for k, v in checks.items() if k not in {"counter_evidence_mentioned", "citations", "keyword_hits", "evidence_hits"} and v is False]
    return {"pass": not hard, "hard_failures": hard, "checks": checks, "missing_contract_fields": missing}


def sh(cmd, check=True):
    return subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True, check=check)


def live_case(case, run_id, client, timeout, stream, keep_evidence):
    sim = str(HERE / "simulate.sh")
    coll = str(HERE / "collect.py")
    # Capture the pre-injection baseline while the target is clean: collecting
    # it after inject makes baseline and fault windows identical.
    started = time.time()
    sh([sys.executable, coll, "--case", case["id"], "--run-id", run_id, "--baseline-only"])
    injected = sh([sim, "inject", case["id"]], check=False)
    if injected.returncode != 0:
        sh([sys.executable, coll, "--purge", run_id], check=False)
        return {
            "id": case["id"], "mode": "live", "run_id": run_id, "pass": False,
            "error": "fault injection failed: " + (injected.stderr or injected.stdout).strip()[-500:],
            "duration_sec": round(time.time() - started, 2), "attempts": 0,
        }
    try:
        sh([sim, "collect", case["id"], "--run-id", run_id])
        manifest = json.loads((RUNS / run_id / "manifest.json").read_text(encoding="utf-8"))
        params = dict(case["prompt_params"])
        params.update({
            "alert_id": manifest["alert_id"],
            "asset_id": manifest["asset_id"],
            "metric_ref": manifest["metric_ref"],
            "support_log_id": manifest["support_log_ids"][0],
            "counter_log_id": manifest["counter_log_ids"][0],
            "first": manifest["created_at"],
            "last": (dt.datetime.now(dt.timezone.utc)).strftime("%Y-%m-%dT%H:%M:%SZ"),
        })
        request = json.loads(json.dumps(case["request"]))
        request["params"]["message"]["parts"][0]["text"] = (
            case["prompt_template"].format(**params)
            + prompt_suffix(params["alert_id"], params["metric_ref"], params["support_log_id"])
        )
        request["params"]["metadata"]["resourceId"] = PREFLIGHT["agent_id"]
        evidence_refs = {
            "alert_id": manifest["alert_id"],
            "metric_ref": manifest["metric_ref"],
            "support_log_ids": manifest["support_log_ids"],
            "counter_log_ids": manifest["counter_log_ids"],
        }
        result = run_case_request(client, request, case, evidence_refs, timeout, stream, "live", run_id)
        return result
    finally:
        sh([sim, "cleanup", case["id"]], check=False)
        if not keep_evidence:
            sh([sys.executable, coll, "--purge", run_id], check=False)


def prompt_suffix(alert_id, metric_ref, support_log_id):
    return (
        " 请使用中文输出。取证与输出要求：必须用 AgentMem 只读工具 read_knowledge / graph_retrieve 精确读取上述"
        " metric_ref、support_log_id、counter_log_id 对应节点的正文内容；"
        f"必须在 evidence 或 citations 中逐字写出完整 ID `{alert_id}`、`{metric_ref}`、`{support_log_id}`"
        "（不得使用静态案例 ID 或省略）；"
        "confidence 必须是字符串 \"high\"、\"medium\" 或 \"low\"（不得使用数字）；"
        "输出必须是严格合法的 JSON（键与字符串仅用双引号，禁止单引号、注释与尾逗号）；"
        "conclusion 与 reasoning_chain 必须指出支持日志中实测到的具体根因进程与机制，"
        "并直接引用指标/日志原文中的精确内核线程名、中断类型、错误字符串或命令参数，不要只写泛称。"
    )

TRANSIENT_MODEL_ERRORS = (
    "STREAM_CLOSED", "model error:", "adapter_timeout", "resource_unreachable",
    "no text part returned",
)
MAX_ATTEMPTS = 5


def is_transient_failure(result, text):
    """Upstream model streams occasionally truncate without message_stop."""
    if "error" in result:
        return True
    return any(m in text for m in TRANSIENT_MODEL_ERRORS)


def run_case_request(client, request, case, evidence_refs, timeout, stream, mode, run_id):
    started = time.time()
    for attempt in range(1, MAX_ATTEMPTS + 1):
        result = a2a_call(client, request, timeout, stream=stream)
        duration = round(time.time() - started, 2)
        if "error" in result:
            if attempt < MAX_ATTEMPTS and is_transient_failure(result, ""):
                time.sleep(3)
                continue
            return {
                "id": case["id"], "mode": mode, "run_id": run_id, "pass": False,
                "error": result["error"], "duration_sec": duration, "attempts": attempt,
            }
        text = extract_text(result)
        state = (result.get("status") or {}).get("state") or "unknown"
        if attempt < MAX_ATTEMPTS and is_transient_failure(result, text):
            time.sleep(2)
            continue
        verdict = assert_case(text, state, case["assert"], evidence_refs)
        return {
            "id": case["id"], "mode": mode, "run_id": run_id, "skill": case["skill"],
            "category": case["category"], "task_id": result.get("id"), "state": state,
            "pass": verdict["pass"], "duration_sec": duration, "attempts": attempt,
            "assert": verdict, "response_excerpt": text[:1200],
        }


PREFLIGHT = {}


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    group = ap.add_mutually_exclusive_group()
    group.add_argument("--static", action="store_true", help="use seeded static bundle only")
    group.add_argument("--live", action="store_true", help="inject faults into the Ubuntu target (default)")
    ap.add_argument("--case", help="run a single scenario id")
    ap.add_argument("--category", help="run all scenarios in one category")
    ap.add_argument("--all", action="store_true", help="run all scenarios")
    ap.add_argument("--dry-run", action="store_true", help="print resolved plan without calling agenthub or the target")
    ap.add_argument("--stream", action="store_true", help="use message/stream (SSE) instead of message/send")
    ap.add_argument("--hub-url", default=env_value("AGENTHUB_URL") or "http://localhost:3500")
    ap.add_argument("--timeout", type=int, default=300, help="per-case A2A timeout in seconds")
    ap.add_argument("--report", help="JSON report path (default: ubuntu-rca/runs/report-<UTC>.json)")
    ap.add_argument("--keep-evidence", action="store_true", help="keep live telemetry and agentmem nodes after each case")
    args = ap.parse_args()

    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    scenarios = catalog["scenarios"]
    selected = scenarios
    if args.case:
        selected = [s for s in scenarios if s["id"] == args.case] or None
        if not selected:
            raise SystemExit("unknown case-id: " + args.case)
    elif args.category:
        selected = [s for s in scenarios if s["category"] == args.category] or None
        if not selected:
            raise SystemExit("unknown category: " + args.category)
    mode = "static" if args.static else "live"

    if args.dry_run:
        print(f"mode={mode} hub={args.hub_url} stream={args.stream} cases={len(selected)}")
        for s in selected:
            print(f"  - {s['id']} [{s['category']}] skill={s['skill']} inject={s['inject']['command']}")
        return 0

    client = HubClient(args.hub_url)
    global PREFLIGHT
    PREFLIGHT = preflight(client)
    print("preflight:", json.dumps(PREFLIGHT, ensure_ascii=False))
    if not PREFLIGHT["ok"]:
        return 2
    if mode == "live":
        res = sh(["docker", "ps", "-q", "-f", "name=^/agenticops-ubuntu-rca-target$"], check=False)
        if not res.stdout.strip():
            print("live target not running; run ./ubuntu-rca/simulate.sh start first", file=sys.stderr)
            return 2

    results = []
    for s in selected:
        case_doc = json.loads((CASES / (s["id"] + ".json")).read_text(encoding="utf-8"))
        print(f"== {s['id']} ({mode}) ==", flush=True)
        if mode == "static":
            request = json.loads(json.dumps(case_doc["request"]))
            request["params"]["message"]["parts"][0]["text"] += prompt_suffix(
                evidence["alert_id"], evidence["metric_ref"], evidence["support_log_ids"][0]
            )
            request["params"]["metadata"]["resourceId"] = PREFLIGHT["agent_id"]
            evidence = {
                "alert_id": case_doc["evidence_refs"]["alert_id"],
                "metric_ref": case_doc["evidence_refs"]["metric_ref"],
                "support_log_ids": case_doc["evidence_refs"]["support_log_ids"],
                "counter_log_ids": case_doc["evidence_refs"]["counter_log_ids"],
            }
            res = run_case_request(client, request, case_doc, evidence, args.timeout, args.stream, "static", None)
        else:
            run_id = s["id"] + "-" + dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ")
            res = live_case(case_doc, run_id, client, args.timeout, args.stream, args.keep_evidence)
        print(f"  {'PASS' if res['pass'] else 'FAIL'} state={res.get('state')} duration={res.get('duration_sec')}s"
              + (f" failures={res['assert']['hard_failures']}" if res.get("assert") else f" error={res.get('error')}"), flush=True)
        results.append(res)

    RUNS.mkdir(parents=True, exist_ok=True)
    report_path = Path(args.report) if args.report else RUNS / ("report-" + dt.datetime.now(dt.timezone.utc).strftime("%Y%m%dT%H%M%SZ") + ".json")
    passed = sum(1 for r in results if r["pass"])
    report = {
        "created_at": dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "mode": mode, "hub_url": args.hub_url, "preflight": PREFLIGHT,
        "total": len(results), "passed": passed, "failed": len(results) - passed,
        "results": results,
    }
    report_path.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"report: {report_path} ({passed}/{len(results)} passed)")
    return 0 if passed == len(results) else 1


if __name__ == "__main__":
    sys.exit(main())
