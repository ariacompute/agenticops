#!/usr/bin/env python3
"""Generate the server topology OKF bundle, SVG and self-contained HTML from catalog.json.

The catalog is the single source of truth shared by the seedable OKF corpus
(demo/agentmem-bundle/topology), the static visualisation (server-topology.*)
and the Vue demo frontend. Reuses the ontology and bundle helpers from
ubuntu-rca/generate.py so both generators stay in sync.
"""

import argparse
import html
import json
import sys
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / "ubuntu-rca"))
from generate import frontmatter, parse_ontology, validate_bundle, yaml_str  # noqa: E402

CATALOG = HERE / "catalog.json"
ONTOLOGY = ROOT / "demo" / "agentmem-bundle" / "ontology.md"
BUNDLE = ROOT / "demo" / "agentmem-bundle"
SVG_PATH = HERE / "server-topology.svg"
HTML_PATH = HERE / "server-topology.html"
AT = "2026-12-28T00:00:00Z"

# Greyscale-only palette, matching agenthub web's monochrome design system.
EDGE_STYLE = {
    "uplinks_to": ("#f5f5f5", ""),
    "connected_to": ("#999999", ""),
    "mounted_in": ("#666666", ' stroke-dasharray="4 4"'),
    "hosts": ("#cccccc", ""),
    "depends_on": ("#777777", ' stroke-dasharray="2 4"'),
}
NODE_FILL = {
    "switch": ("#f5f5f5", "#0d0d0d"),
    "rack": ("#2e2e2e", "#f5f5f5"),
    "server": ("#666666", "#f5f5f5"),
    "service": ("#999999", "#0d0d0d"),
}


def flatten_edges(nodes):
    return [
        {"from": node["id"], **edge}
        for node in nodes
        for edge in node.get("edges", [])
    ]


def validate_catalog(catalog, node_types, edge_types):
    errors = []
    nodes = catalog["nodes"]
    by_id = {n["id"]: n for n in nodes}
    if len(by_id) != len(nodes):
        errors.append("duplicate node ids in catalog")
    for node in nodes:
        if node["type"] not in node_types:
            errors.append(f"{node['id']}: unknown node type {node['type']}")
        if not isinstance(node.get("properties", {}), dict):
            errors.append(f"{node['id']}: properties must be a string map")
    for edge in flatten_edges(nodes):
        src, dst, etype = edge["from"], edge["to"], edge["type"]
        if src not in by_id or dst not in by_id:
            errors.append(f"dangling edge {src} -{etype}-> {dst}")
            continue
        if etype not in edge_types:
            errors.append(f"unknown edge type {etype}")
            continue
        allowed_from, allowed_to = edge_types[etype]
        if by_id[src]["type"] not in allowed_from or by_id[dst]["type"] not in allowed_to:
            errors.append(f"edge {etype} invalid from {by_id[src]['type']} to {by_id[dst]['type']}")
    return errors


def mermaid(catalog):
    lines = ["flowchart TB"]
    for node in catalog["nodes"]:
        lines.append(f'  {node["id"].replace("/", "_")}["{node["label"]} ({node["type"]})"]')
    for edge in flatten_edges(catalog["nodes"]):
        lines.append(
            f'  {edge["from"].replace("/", "_")} -->|{edge["type"]}| {edge["to"].replace("/", "_")}'
        )
    return "\n".join(lines) + "\n"


def okf_docs(catalog):
    docs = {}
    by_id = {n["id"]: n for n in catalog["nodes"]}
    rows = []
    for node in catalog["nodes"]:
        ref = node["id"]
        source = f"src-{ref}"
        edges = node.get("edges", [])
        fields = {
            "type": node["type"],
            "title": node["label"],
            "description": node["description"],
            "visibility": "public",
            "verified": [{"by": "human:ops-oncall", "at": AT}],
            "sources": [{"id": source, "resource": ref, "title": f"通用机房拓扑 {ref}"}],
            "graph": {
                "node": {"label": node["label"], "properties": node.get("properties", {})},
                "edges": [
                    {"to": e["to"], "type": e["type"], "evidence": source}
                    for e in edges
                ],
            },
        }
        props = "\n".join(f"| {k} | {yaml_str(v)} |" for k, v in node.get("properties", {}).items())
        out_edges = "\n".join(
            f"| {e['type']} | {by_id[e['to']]['label']} (`{e['to']}`) |"
            for e in edges
        ) or "| — | — |"
        body = (
            f"# {node['label']}\n\n{node['description']}\n\n"
            f"概念 ID：`{ref}`\n\n"
            f"## 属性\n\n| 字段 | 值 |\n| --- | --- |\n{props}\n\n"
            f"## 出边\n\n| 关系 | 目标 |\n| --- | --- |\n{out_edges}\n"
        )
        docs[ref] = frontmatter(fields) + body
        rows.append((node["type"], node["label"], ref, len(edges)))
    overview_fields = {
        "type": "report",
        "title": "通用机房服务器拓扑总览",
        "description": catalog["description"],
        "visibility": "public",
        "verified": [{"by": "human:ops-oncall", "at": AT}],
        "sources": [{"id": "src-topology/overview", "resource": "topology/overview", "title": "通用机房拓扑总览"}],
    }
    table = "\n".join(
        f"| {t} | {label} | `{ref}` | {count} |" for t, label, ref, count in rows
    )
    docs["topology/overview"] = (
        frontmatter(overview_fields)
        + "# 通用机房服务器拓扑总览\n\n"
        + catalog["description"]
        + "\n\n## 节点清单\n\n| 类型 | 名称 | 概念 ID | 出边 |\n| --- | --- | --- | --- |\n"
        + table
        + "\n\n## Mermaid 拓扑图\n\n```mermaid\n"
        + mermaid(catalog)
        + "```\n\n查询示例：`核心交换机 接入交换机 机架 服务器 拓扑`\n"
    )
    return docs


def positions(catalog):
    """Deterministic layered coordinates: core -> access -> rack -> server -> service."""
    cols = [180, 520, 860, 1200]
    pos = {}
    cores = [n["id"] for n in catalog["nodes"] if n["type"] == "switch" and n.get("role") == "core"]
    for i, cid in enumerate(cores):
        pos[cid] = (550 + i * 300, 70)
    accesses = [n["id"] for n in catalog["nodes"] if n["type"] == "switch" and n.get("role") == "access"]
    for i, aid in enumerate(accesses):
        pos[aid] = (cols[i % len(cols)], 210)
    racks = [n["id"] for n in catalog["nodes"] if n["type"] == "rack"]
    for i, rid in enumerate(racks):
        pos[rid] = (cols[i % len(cols)], 340)
    servers = [n["id"] for n in catalog["nodes"] if n["type"] == "server"]
    by_rack = defaultdict(list)
    for sid in servers:
        rack = next((e["to"] for e in next(n for n in catalog["nodes"] if n["id"] == sid)["edges"] if e["type"] == "mounted_in"), racks[0])
        by_rack[rack].append(sid)
    for i, rid in enumerate(racks):
        for j, sid in enumerate(by_rack[rid]):
            pos[sid] = (cols[i % len(cols)] - 80 + j * 160, 490)
    service_nodes = [n["id"] for n in catalog["nodes"] if n["type"] == "service"]
    for i, sid in enumerate(service_nodes):
        pos[sid] = (180 + i * 200, 700)
    return pos


def svg_markup(catalog, pos, interactive=True):
    by_id = {n["id"]: n for n in catalog["nodes"]}
    w, h = 1380, 800
    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" role="img" aria-label="{html.escape(catalog["name"])}">',
        "  <defs>",
        '    <marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse"><path d="M0 0 10 5 0 10z" fill="#777777"/></marker>',
        "  </defs>",
        f'  <rect width="{w}" height="{h}" fill="#050505"/>',
    ]
    for label, y in [("核心交换机", 30), ("接入交换机", 170), ("机柜", 300), ("物理服务器", 450), ("业务服务", 660)]:
        out.append(f'  <text x="24" y="{y}" fill="#777777" font-size="12" font-family="sans-serif">{label}</text>')
    for edge in flatten_edges(catalog["nodes"]):
        x1, y1 = pos[edge["from"]]
        x2, y2 = pos[edge["to"]]
        color, dash = EDGE_STYLE.get(edge["type"], ("#777777", ""))
        cy = (y1 + y2) / 2
        path = f"M{x1} {y1 + 22} C{x1} {cy}, {x2} {cy}, {x2} {y2 - 22}"
        out.append(
            f'  <path d="{path}" fill="none" stroke="{color}" stroke-width="1.2"{dash} '
            f'marker-end="url(#arrow)" opacity="0.75"><title>{html.escape(edge["from"] + " -" + edge["type"] + "-> " + edge["to"])}</title></path>'
        )
    for node in catalog["nodes"]:
        x, y = pos[node["id"]]
        fill, ink = NODE_FILL.get(node["type"], ("#666666", "#f5f5f5"))
        attrs = f' data-id="{html.escape(node["id"])}"' if interactive else ""
        out.append(f'  <g class="topo-node"{attrs} tabindex="0">')
        out.append(f'    <rect x="{x - 78}" y="{y - 22}" width="156" height="44" rx="10" fill="{fill}" stroke="#f5f5f5" stroke-opacity="0.16"/>')
        out.append(f'    <text x="{x}" y="{y - 2}" text-anchor="middle" fill="{ink}" font-size="13" font-weight="600" font-family="sans-serif">{html.escape(node["label"])}</text>')
        out.append(f'    <text x="{x}" y="{y + 14}" text-anchor="middle" fill="{ink}" fill-opacity="0.65" font-size="10" font-family="monospace">{html.escape(node["type"])}</text>')
        out.append("  </g>")
    out.append("</svg>")
    return "\n".join(out) + "\n"


def html_markup(catalog, svg):
    data = json.dumps(catalog, ensure_ascii=False).replace("</", "<\\/")
    return f"""<!doctype html>
<html lang="zh-CN">
  <head>
    <meta charset="UTF-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1.0" />
    <title>{html.escape(catalog["name"])}</title>
    <style>
      :root {{ color-scheme: dark; --bg:#050505; --surface:#0d0d0d; --stroke:rgba(255,255,255,.16); --text:#f5f5f5; --muted:rgba(255,255,255,.7); }}
      [data-theme='light'] {{ color-scheme: light; --bg:#f5f5f5; --surface:#fff; --stroke:rgba(0,0,0,.16); --text:#0d0d0d; --muted:rgba(0,0,0,.7); }}
      * {{ box-sizing:border-box; }} body {{ margin:0; background:var(--bg); color:var(--text); font:14px/1.55 system-ui,'PingFang SC',sans-serif; }}
      header {{ display:flex; align-items:center; gap:16px; padding:14px 24px; border-bottom:1px solid var(--stroke); }}
      h1 {{ font-size:18px; margin:0; font-weight:600; }} .spacer {{ flex:1; }}
      a, button {{ color:var(--text); background:transparent; border:1px solid var(--stroke); border-radius:8px; padding:6px 12px; text-decoration:none; cursor:pointer; font:inherit; }}
      main {{ display:grid; grid-template-columns:1fr 300px; gap:16px; padding:16px 24px; }}
      .canvas, aside {{ background:var(--surface); border:1px solid var(--stroke); border-radius:14px; overflow:auto; }}
      svg {{ display:block; width:100%; height:auto; }}
      [data-theme='light'] svg > rect:first-of-type {{ fill:#f5f5f5; }}
      aside {{ padding:16px; }} aside h2 {{ font-size:15px; margin:0 0 8px; }}
      dl {{ display:grid; grid-template-columns:auto 1fr; gap:4px 12px; margin:12px 0; font-size:12px; }}
      dt {{ color:var(--muted); }} dd {{ margin:0; font-family:monospace; word-break:break-all; }}
      @media (max-width:900px) {{ main {{ grid-template-columns:1fr; }} }}
    </style>
  </head>
  <body>
    <header>
      <h1>{html.escape(catalog["name"])}</h1>
      <span>{len(catalog["nodes"])} 节点 / {len(flatten_edges(catalog["nodes"]))} 边</span>
      <span class="spacer"></span>
      <button id="theme" type="button">切换主题</button>
      <a href="{html.escape(catalog["console_url"])}" target="_blank" rel="noopener">AgentMem 控制台</a>
    </header>
    <main>
      <div class="canvas">{svg}</div>
      <aside><h2>节点属性</h2><p id="hint">点击拓扑中的节点查看概念 ID 与属性。</p><div id="detail"></div></aside>
    </main>
    <script>
      const catalog = {data};
      const byId = Object.fromEntries(catalog.nodes.map(n => [n.id, n]));
      const detail = document.getElementById('detail');
      document.getElementById('hint').hidden = true;
      function show(id) {{
        const n = byId[id]; if (!n) return;
        const rows = [['concept_id', n.id], ['type', n.type], ...Object.entries(n.properties || {{}}),
          ...(n.edges || []).map(e => ['edge:' + e.type, e.to])];
        detail.innerHTML = '<h2>' + n.label + '</h2><dl>' +
          rows.map(([k, v]) => '<dt>' + k + '</dt><dd>' + v + '</dd>').join('') + '</dl>';
      }}
      document.querySelectorAll('.topo-node').forEach(el => {{
        el.addEventListener('click', () => show(el.dataset.id));
        el.addEventListener('keydown', e => {{ if (e.key === 'Enter') show(el.dataset.id); }});
      }});
      document.getElementById('theme').addEventListener('click', () => {{
        const root = document.documentElement;
        root.dataset.theme = root.dataset.theme === 'light' ? 'dark' : 'light';
      }});
    </script>
  </body>
</html>
"""


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--check", action="store_true", help="validate generated files without writing")
    args = ap.parse_args()

    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    node_types, edge_types = parse_ontology(ONTOLOGY)
    errors = validate_catalog(catalog, node_types, edge_types)
    if errors:
        print("\n".join("ERROR: " + e for e in errors), file=sys.stderr)
        return 1

    wanted = {}
    for ref, content in okf_docs(catalog).items():
        wanted[BUNDLE / (ref + ".md")] = content
    pos = positions(catalog)
    wanted[SVG_PATH] = svg_markup(catalog, pos, interactive=False)
    wanted[HTML_PATH] = html_markup(catalog, svg_markup(catalog, pos, interactive=True))

    if args.check:
        for path, content in wanted.items():
            if not path.exists() or path.read_text(encoding="utf-8") != content:
                print(f"ERROR: out of date or missing: {path}", file=sys.stderr)
                return 1
        bundle_errors, _ = validate_bundle(ROOT / "demo" / "agentmem-bundle", node_types, edge_types)
        if bundle_errors:
            print("\n".join("ERROR: " + e for e in bundle_errors), file=sys.stderr)
            return 1
        print(f"topology check ok: {len(catalog['nodes'])} nodes, {len(flatten_edges(catalog['nodes']))} edges")
        return 0

    for path, content in wanted.items():
        path.parent.mkdir(parents=True, exist_ok=True)
        if not path.exists() or path.read_text(encoding="utf-8") != content:
            path.write_text(content, encoding="utf-8")
    bundle_errors, _ = validate_bundle(ROOT / "demo" / "agentmem-bundle", node_types, edge_types)
    if bundle_errors:
        print("\n".join("ERROR: " + e for e in bundle_errors), file=sys.stderr)
        return 1
    print(f"generated {len(wanted)} topology files from catalog.json")
    return 0


if __name__ == "__main__":
    sys.exit(main())
