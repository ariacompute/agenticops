# AgenticOps Web Demo

Vue 3 + Vite demo frontend for the AgenticOps stack, styled after `agenthub/web`
(monochrome black/white/grey, shared Aria Compute `BrandMark` page logo and
`favicon.svg` / `favicon-dark.svg` browser tab icons).

- **AgentHub 对话**: `POST /api/auth/login` (or `ahk_` API key), `GET /api/resources`,
  `POST /a2a` `message/stream` (SSE) with a text part plus inline base64 file parts, and
  optional `POST /api/files` multipart upload. A2A body cap is 1 MiB (~700 KiB raw files).
- **AgentMem 拓扑图**: loads `../server-topology/catalog.json`, renders the
  core → access → rack → server → service layered SVG, and writes nodes/edges via
  `PUT /v1/graph/node` + `POST /v1/graph/edges` with Bearer token.

In production Compose serves the prebuilt `dist/` via `nginx:alpine` (`demo-web`)
and proxies `/agenthub/*` → `http://agenthub:3500` and `/agentmem/*` →
`http://agentmem:8080` over the shared `agenthub-edge` network (same-origin, no
public domain hop, clearing `Origin` to satisfy upstream CSRF/Origin checks). The
`/agenthub/` proxy uses `proxy_buffering off`, `proxy_read_timeout 3600s` and
`client_max_body_size 64m` so SSE streams and shared-file uploads are not cut short.
The page is published at `https://agenticops.ariacompute.com` via Cloudflare Tunnel.

## Local development

```bash
cd web
npm install
npm run dev     # http://127.0.0.1:5173
npm run build   # refreshes web/dist (committed for the no-local-build Compose stack)
```

`vite dev` proxies `/agenthub` and `/agentmem` to the host-published ports of the
same in-stack services (`127.0.0.1:3500` / `127.0.0.1:8080`, overridable with
`AGENTHUB_API_ORIGIN` / `AGENTMEM_API_ORIGIN`) and serves `/topology/catalog.json`
from `../server-topology/catalog.json`.

Credentials entered in the UI live only in the browser's `sessionStorage` and
are never bundled into `dist/`.
