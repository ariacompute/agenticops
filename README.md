# AgenticOps

[English](README.md) | [中文](README_cn.md)

AgenticOps is a single Docker Compose stack that starts **agent**, **agenthub** and **agentmem**
together. Application images are pulled from Docker Hub under the `ariacompute` namespace with the
`latest` tag; the stack never builds images locally. Almost all runtime configuration comes from the
three env files next to `docker-compose.yml`; `agent-cloud`'s direct bind address and port, the A2A
origin, the console's public base URL and cookie flag, agentmem's CORS allowlist and the thinking
filter's host address and port are Compose interpolation values instead (see Important Compose
details).

The Compose project name is `agenticops`, so containers are named `agenticops-<service>-1`.

## Services

| Service | Image | Host ports | Notes |
| --- | --- | --- | --- |
| `agent-cloud` | `ariacompute/agent-cloud:latest` | `127.0.0.1:3000`, `172.17.0.1:8787` (defaults of `CLOUD_BIND_HOST` / `CLOUD_PORT` and `THINKING_FILTER_HOST` / `THINKING_FILTER_PORT`) | Agent runtime; direct API loopback by default; the unauthenticated thinking filter is published only on the Docker bridge gateway |
| `agenthub` | `ariacompute/agenthub:latest` | `3500` | Console, A2A and `/api/*` |
| `agentmem` | `ariacompute/agentmem-server:latest` | `127.0.0.1:8080` | API and embedded console |
| `agent-postgres` | `pgvector/pgvector:pg16` | none (internal only) | Alias `postgres` on `agent-net` |
| `agenthub-postgres` | `postgres:16-alpine` | none (internal only) | Alias `postgres` on `agenthub-data`; listens on `5434` |
| `agentmem-postgres` | `pgvector/pgvector:pg16` | none (internal only) | Alias `postgres` on `agentmem-net` |
| `agenthub-files-init` | `ariacompute/agenthub:latest` | none | One-shot volume ownership fix (UID/GID `10001`); exits after `up` |
| `demo-web` | `nginx:alpine` | `127.0.0.1:8081` (defaults of `DEMO_WEB_BIND_HOST` / `DEMO_WEB_PORT`) | Vue demo console (`web/dist`), same-origin proxies to the public agenthub/agentmem APIs; published as `https://agenticops.ariacompute.com` |

The four services backed by `ariacompute/agent-cloud:latest`, `ariacompute/agenthub:latest` and
`ariacompute/agentmem-server:latest` set `pull_policy: ${AGENTICOPS_PULL_POLICY:-always}`, so every
`docker compose up` refreshes the `latest` images by default. An offline installation sets
`AGENTICOPS_PULL_POLICY=never` in `.env` and uses the preloaded images instead. There is no `build:`
section anywhere in the file.

Three PostgreSQL containers are deliberately separate. Each one is attached to its own network with
the alias `postgres`, so the DSNs already written in the env files (`postgres:5432`, `postgres:5434`)
work unchanged and the databases cannot cross-talk. None of the three publishes a host port: each is
reachable only from the application container on its own network. For host-side `psql` / `pg_dump`,
go through the container instead, e.g.
`docker compose exec agenthub-postgres psql -U agenthub -d agenthub`. Volumes are also uniquely named:
`agent-pgdata`, `agent-credentials`, `agenthub-pgdata`, `agenthub-backups`, `agenthub-files`,
`agentmem-pgdata`, `agentmem-data`.

> This stack does **not** include a TLS reverse proxy for the three core services.
> `agent-cloud`'s direct API port is bound to `127.0.0.1:3000` by default and `agentmem` to
> `127.0.0.1:8080`, so a reverse proxy on the same host can reach them; a reverse proxy on another
> host requires setting `CLOUD_BIND_HOST=0.0.0.0` (or its address) in `.env` or on the command line.
> `agenthub` publishes `3500`. The only nginx container is `demo-web`, which serves the Vue demo
> and reverse-proxies `/agenthub/*` and `/agentmem/*` to the public HTTPS API domains. Terminate
> TLS in your own reverse proxy or Cloudflare Tunnel when deploying beyond localhost.

## Configuration

| File | Consumed by | Purpose |
| --- | --- | --- |
| `agent.env` | `agent-postgres`, `agent-cloud` | `POSTGRES_*` for the database; all agent runtime settings |
| `agenthub.env` | `agenthub` | Bootstrap admin, session, features, `DATABASE_URL`, dsh reclaim scheduler, etc. |
| `agentmem.env` | `agentmem-postgres`, `agentmem` | `POSTGRES_*`, `AGENTMEM_PG_DSN`, auth tokens, etc. |
| `secrets/agent-cloud-admin-key` | `agenthub` (read-only mount) | Bearer token for the dsh reclaim admin endpoint; generated from `agent.env`'s `AGENT_CLOUD_API_KEY`, untracked |
| `.env` (optional, untracked) | Compose interpolation | Host-level switches: pull policy, `DOCKER_GID`, public URLs, proxy addresses, demo-web API origins, etc. |
| `web/dist/`, `web/nginx.conf.template` | `demo-web` (read-only mounts) | Prebuilt Vue demo console and nginx template (rendered with `envsubst` at startup); no local image build |
| `server-topology/` | `demo-web` (read-only mount) | `catalog.json` single source of truth plus generated OKF docs, SVG and HTML for the server topology example |

Important Compose details:

- `env_file` injects variables into the container, but Compose `${...}` interpolation **does not**
  read those files. Ports are therefore written as literals in `docker-compose.yml`, with two
  exceptions: `agent-cloud` direct API is published as
  `${CLOUD_BIND_HOST:-127.0.0.1}:${CLOUD_PORT:-3000}:3000`, and the thinking filter is published as
  `${THINKING_FILTER_HOST:-172.17.0.1}:${THINKING_FILTER_PORT:-8787}:8787`. The cloud API stays on
  loopback unless overridden; the filter has no authentication, so its host side defaults to the
  Docker bridge gateway rather than `0.0.0.0`. If you change any other port in an env file, change
  the corresponding `ports:` entry too.
- `environment:` takes precedence over `env_file`. The stack only overrides values that are missing
  or must differ inside the container: `CONTROL_PLANE_URL` for `agent-cloud`, `PATH` for `agenthub`, and
  `AGENTMEM_ADDR` / `AGENTMEM_GIT_ROOT` for `agentmem`. It also sets `HTTP_PROXY`, `HTTPS_PROXY`,
  `http_proxy` and `https_proxy` on those three services from the `AGENTICOPS_HTTP_PROXY` /
  `AGENTICOPS_HTTPS_PROXY` interpolation values (empty by default). The override exists because a
  Docker CLI `proxies` config (`~/.docker/config.json`) injects a host-loopback proxy no container
  can reach; the variables let a host that only reaches the internet through a local proxy hand the
  containers a reachable one instead.
  `NO_PROXY` (default `host.docker.internal,localhost,127.0.0.1,agenthub,agent-cloud,agentmem,postgres`)
  keeps in-stack and host-gateway traffic off the proxy. On a WSL2 + Clash host, Clash usually listens
  only on the host loopback `127.0.0.1:7897`, which containers cannot reach (`127.0.0.1` is the
  container itself), and the Windows host address is usually unreachable too. Start a container-reachable
  relay on WSL first — the archived `host/agenthub-egress-relay.py` and its systemd user unit
  `host/agenthub-egress-relay.service` forward `0.0.0.0:17897` to `127.0.0.1:7897` (install steps
  below) — then set these values in the untracked
  `.env`:
  `AGENTICOPS_HTTP_PROXY=http://host.docker.internal:17897` and
  `AGENTICOPS_HTTPS_PROXY=http://host.docker.internal:17897`. Only when Clash has allow-lan enabled
  and containers can actually dial the host's `7897` directly should you use
  `http://host.docker.internal:7897`.
- Eight values are deliberately Compose interpolation values rather than env-file values, because
  `${...}` reads the shell and an untracked `.env`, never `env_file`: `CLOUD_BIND_HOST`
  (`agent-cloud`, default `127.0.0.1`, loopback), `CLOUD_PORT` (`agent-cloud`, default `3000`),
  `A2A_PUBLIC_URL` (`agent-cloud`, default `http://localhost:3000`),
  `AGENTHUB_PUBLIC_BASE_URL` (default empty), `AGENTHUB_COOKIE_SECURE` (default `false`),
  `AGENTMEM_ALLOWED_ORIGINS` (default empty), `THINKING_FILTER_HOST` (`agent-cloud`, default
  `172.17.0.1`, the Docker bridge gateway) and `THINKING_FILTER_PORT` (default `8787`; keep the host
  port in sync with `DSH_THINKING_FILTER_URL` in `agent.env`, because a sandbox dials the filter
  through the host). `A2A_EXTRA_HOSTS` (default `host.docker.internal:host-gateway`) sets the
  `agent-cloud` `extra_hosts` entry. The literals in the env files (including `CLOUD_BIND_HOST` /
  `CLOUD_PORT` in `agent.env`) are shadowed while running under Compose; pass the values on the
  command line or in `.env`. Do not copy any other `${KEY:-default}` blocks from the
  upstream compose files — they would silently replace `prod` and other env-file values.
- `group_add` defaults to `998`, matching `DOCKER_GID` in `agent.env`. It is a Compose interpolation
  value, not an env-file value. If the host Docker socket has another group, pass it on the command
  line (see below).
- `agenthub-postgres` uses `agenthub` as database/user/password to match `agenthub.env`'s
  `DATABASE_URL`. If you change that DSN, update the database service as well.
- `agenthub` and `agent-cloud` share the dedicated `agent-api` network, so agenthub's
  `AGENTHUB_DSH_RECLAIM_TARGETS=http://agent-cloud:3000` resolves without exposing either
  service to the other's database network. Do not attach `agenthub` to `agent-net`: both
  `agent-net` and `agenthub-data` carry a `postgres` alias, which would make agenthub's own
  `DATABASE_URL` ambiguous.
- The dsh reclaim token is mounted read-only at `/run/secrets/agent-cloud-admin-key` and
  referenced by `AGENTHUB_DSH_RECLAIM_TOKEN_FILE`. The file must be readable by the agenthub
  image's UID `10001`; `offline/configure.sh` creates it from `AGENT_CLOUD_API_KEY` with
  mode `0644` inside a `0700` `secrets/` directory. Regenerate it whenever
  `AGENT_CLOUD_API_KEY` changes, and never commit it.

### `.env` configuration

`.env` is an optional host-level Compose interpolation file. It is untracked and is not an
`env_file`: its keys are not injected into containers wholesale; only keys that `docker-compose.yml`
explicitly references as `${...}` take effect. Common settings:

| Key | Default | Purpose |
| --- | --- | --- |
| `AGENTICOPS_PULL_POLICY` | `always` | Set to `never` on air-gapped hosts to use preloaded images |
| `DOCKER_GID` | `998` | Host Docker socket group; check with `stat -c '%g' /var/run/docker.sock` |
| `CLOUD_BIND_HOST` | `127.0.0.1` | Host address for `agent-cloud` direct API; loopback by default, set to `0.0.0.0` (or another address) only when a reverse proxy on another host needs direct access |
| `CLOUD_PORT` | `3000` | Host port for `agent-cloud` direct API |
| `THINKING_FILTER_HOST` | `172.17.0.1` | Host address for the unauthenticated thinking filter; keep it on the Docker bridge gateway, not `0.0.0.0` |
| `THINKING_FILTER_PORT` | `8787` | Host port for the thinking filter; change `DSH_THINKING_FILTER_URL` in `agent.env` together |
| `A2A_PUBLIC_URL` | `http://localhost:3000` | `agent-cloud` URL advertised on its Agent Card; use the in-stack `http://agent-cloud:3000` when agenthub calls long A2A turns directly |
| `AGENTHUB_PUBLIC_BASE_URL` | empty | Public agenthub URL |
| `AGENTHUB_COOKIE_SECURE` | `false` | Set to `true` when every browser entry is HTTPS |
| `AGENTMEM_ALLOWED_ORIGINS` | empty | agentmem CORS allowlist |
| `AGENTICOPS_HTTP_PROXY` / `AGENTICOPS_HTTPS_PROXY` | empty | Outbound proxy injected into `agent-cloud`, `agenthub` and `agentmem`; must be container-reachable |
| `AGENTICOPS_NO_PROXY` | `host.docker.internal,localhost,127.0.0.1,agenthub,agent-cloud,agent-cloud-tls,agentmem,postgres` | Hosts bypassing that proxy; keep `agent-cloud` in-stack traffic direct |
| `DEMO_WEB_BIND_HOST` / `DEMO_WEB_PORT` | `127.0.0.1` / `8081` | Host bind address and port for the Vue demo console (`demo-web`) |
| `AGENTHUB_API_ORIGIN` | `http://agenthub:3500` | In-stack HTTP origin proxied same-origin by `demo-web` at `/agenthub/*` over `agenthub-edge` |
| `AGENTMEM_API_ORIGIN` | `http://agentmem:8080` | In-stack HTTP origin proxied same-origin by `demo-web` at `/agentmem/*` over `agenthub-edge` |

After changing `.env`, recreate the affected containers for the values to take effect (`environment:`
is read when a container is created):

```bash
docker compose up -d --force-recreate agenthub agent-cloud agentmem
```

Verify the proxy reached the container and the model gateway is reachable through it (model probes
depend on this path):

```bash
docker exec agenticops-agenthub-1 env | grep -i proxy
docker exec agenticops-agenthub-1 sh -c 'for i in 1 2 3; do wget -q -O /dev/null --timeout=10 https://gateway.ariacompute.com/v1/models && echo ok || echo fail; done'
```

### Host egress relay (WSL2 + Clash)

```bash
mkdir -p ~/.local/bin ~/.config/systemd/user
install -m 0755 host/agenthub-egress-relay.py ~/.local/bin/agenthub-egress-relay.py
install -m 0644 host/agenthub-egress-relay.service ~/.config/systemd/user/agenthub-egress-relay.service
systemctl --user daemon-reload
systemctl --user enable --now agenthub-egress-relay
systemctl --user is-active agenthub-egress-relay
```

The relay dials Clash with a 5 s connect timeout and must clear it afterwards
(`upstream.settimeout(None)`): leaving the connect timeout on the connected socket closes idle SSE
streams (model reasoning or tool calls pausing for more than five seconds), which surfaces as
`resource_unreachable` in the agenthub task trace. The unit restarts the relay automatically
(`Restart=always`).

### Model gateway base URL

`GATEWAY_BASE_URL` in `agent.env` is normalized for dsh's default `deepseek-official` provider: a
trailing `/v1` is stripped, then `/anthropic/v1` is appended unless the value already ends in
`/anthropic/v1`. Point it at an Anthropic-compatible endpoint root, not an OpenAI-compatible
`compatible-mode` URL. For DashScope use
`GATEWAY_BASE_URL=https://dashscope.aliyuncs.com/apps/anthropic/v1`; the value
`https://dashscope.aliyuncs.com/compatible-mode` becomes
`/compatible-mode/anthropic/v1/messages` and returns HTTP 404 in the task trace.

### Thinking filter max_tokens cap

dsh's `deepseek-official` adapter sends `max_tokens: 256000` on every request. Gateways with a lower
per-model ceiling (for example DashScope's `qwen-flash-2025-07-28` at `32768`) reject it with
`INVALID_REQUEST ... Range of max_tokens should be [1, 32768]`. Set
`DSH_THINKING_FILTER_MAX_TOKENS=32768` in `agent.env` to clamp oversized values at the thinking
filter proxy; unset leaves dsh's value untouched. If long `high`-effort reasoning streams are
truncated upstream (`STREAM_CLOSED`), also set `DSH_THINKING_FILTER_REASONING_EFFORT=medium` to
shorten them. For a busy local harness, set `DSH_POOL_DYNAMIC=0`, `DSH_POOL_MAX=16` and
`DSH_IDLE_TTL_SEC=120` so transient host memory pressure cannot shrink the dsh pool to one runtime.
When the model gateway stalls or truncates SSE streams without `message_stop` (`STREAM_CLOSED`),
set `DSH_THINKING_FILTER_STREAM_RETRIES=3` to buffer and retry upstream streams before dsh sees them.

## Before you start

1. Install Docker Engine with Compose v2 (`docker compose version`). On WSL2 with a Docker Hub
   proxy, see the proxy notes in the [docker README](https://github.com/ariacompute/docker).
2. Make sure host port `3000` (bound to `127.0.0.1:3000` by default; see `CLOUD_BIND_HOST` /
   `CLOUD_PORT`), the thinking filter on `172.17.0.1:8787` (or `THINKING_FILTER_HOST` /
   `THINKING_FILTER_PORT`), `3500` and `127.0.0.1:8080` are free. On Ubuntu, check them with `ss`:

   ```bash
   sudo ss -ltnp '( sport = :3000 or sport = :8787 or sport = :3500 or sport = :8080 )'
   ```

   No output means none of the ports are listening. If the output shows `127.0.0.1:8080`, that
   loopback-bound port is already in use. No database port appears here: all three publish nothing,
   so a host-installed PostgreSQL keeps its `5432` untouched.
3. Create the skills directory and make it writable by the image user (UID `10001`):

   ```bash
   mkdir -p ~/.ariacompute/skills
   sudo chown -R 10001:10001 ~/.ariacompute/skills
   ```

4. Replace the placeholder values in the env files before a real deployment:

   - `agent.env`: `GATEWAY_API_KEY`, `AGENT_CREDENTIAL_MASTER_KEY`, `AGENT_CLOUD_API_KEY`.
   - `agenthub.env`: `AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD`; uncomment and set
     `AGENTHUB_ENCRYPTION_KEY` (at least 32 bytes) and `AGENTHUB_PUSH_SECRET` (at least 16 bytes).
     `AGENTHUB_ENV=prod` refuses to start without them. For the agentmem MCP demo, uncomment and set
     `AGENTMEM_MCP_TOKEN` to the raw integration token.
   - `agentmem.env`: `POSTGRES_PASSWORD`, the password embedded in `AGENTMEM_PG_DSN`, and
     `AGENTMEM_AUTH_TOKENS` — replace the placeholder with **two** digest entries (the console token
     and the digest of `AGENTMEM_MCP_TOKEN`), as documented in the file. With only the console entry,
     agenthub's MCP connector gets 401 and the demo record probes `degraded`.

   `offline/configure.sh` handles both agentmem tokens automatically: it generates distinct console
   and MCP tokens, writes both SHA-256 digests into `AGENTMEM_AUTH_TOKENS`, and uncomments and sets
   `AGENTMEM_MCP_TOKEN` in `agenthub.env`. A manual deployment must do the same before
   `deploy-demos.sh start` can call the agentmem MCP endpoint.

   The agenthub dsh reclaim scheduler is enabled by default in `agenthub.env` and
   authenticates with the same admin key as `agent-cloud`. After setting
   `AGENT_CLOUD_API_KEY` in `agent.env`, generate the read-only token file (mode `0644` is
   required because agenthub runs as UID `10001`; the `0700` directory keeps other host users
   out):

   ```bash
   install -d -m 0700 secrets
   (umask 022; sed -n 's/^AGENT_CLOUD_API_KEY=//p' agent.env | head -n1 > secrets/agent-cloud-admin-key)
   chmod 0644 secrets/agent-cloud-admin-key
   ```

   `offline/configure.sh` creates this file automatically. Compose mounts it read-only into
   agenthub at `/run/secrets/agent-cloud-admin-key`; if the file is missing, Compose refuses
   to start agenthub rather than creating a directory in its place.

   `AGENTHUB_COOKIE_SECURE` in `agenthub.env` is a choice rather than a placeholder: keep it `true`
   when every browser entry is HTTPS, and set it `false` while a browser must still sign in on
   `http://<host>:3500`, because a `Secure` cookie is dropped over plain HTTP. This repository ships
   `false`, and Compose supplies `${AGENTHUB_COOKIE_SECURE:-false}`; set
   `AGENTHUB_COOKIE_SECURE=true` on the command line or in `.env` when every entry is HTTPS.

5. `agent-cloud` starts sandbox containers at runtime. Compose does not pull that image for you:

   ```bash
   docker pull ariacompute/agent-dsh-sandbox:latest
   ```

   The shipped `AGENT_EGRESS_ENFORCEMENT=off` (with `AGENT_ALLOW_UNENFORCED_EGRESS=1`) needs no
   egress sidecar. Switching to `proxy` requires a reachable `AGENT_EGRESS_PROXY_URL` (boot fails
   when it is missing or unreachable); switching to `network` also needs
   `ariacompute/agent-egress-proxy:latest` pulled and retagged as `:local`.
   Browser images are only needed when `ARIACOMPUTE_BROWSER_ENGINE` is configured.
6. The sandbox Docker provider shells out to a `docker` CLI, which the agenthub image does not ship.
   Put a static CLI into the files volume before starting; the compose `PATH` already looks there:

   ```bash
   DOCKER_CLI_VERSION=29.10.1
   curl -fsSL "https://download.docker.com/linux/static/stable/x86_64/docker-${DOCKER_CLI_VERSION}.tgz" -o /tmp/docker-cli.tgz
   mkdir -p /opt
   tar -xzf /tmp/docker-cli.tgz -C /opt docker/docker
   docker run --rm \
     -v agenticops_agenthub-files:/data \
     -v /opt/docker:/src/docker:ro \
     debian:bookworm-slim \
     sh -c 'mkdir -p /data/docker-bin && install -m 0755 /src/docker/docker /data/docker-bin/docker && chown 10001:10001 /data/docker-bin /data/docker-bin/docker'
   ```

   `agenticops_agenthub-files` is `<project>_agenthub-files`; confirm the exact name with
   `docker volume ls`. Without the CLI the provider warns at boot and refuses every sandbox and
   computer (`sandbox_unsupported`). If you add it later, restart `agenthub` or call
   `POST /api/sandbox-providers/refresh`; `docker compose exec agenthub docker info` must reach the
   host daemon (the socket and `DOCKER_GID` are already wired here).
7. `agent-cloud` always carries a `host.docker.internal:host-gateway` mapping, while Compose defaults
   `A2A_PUBLIC_URL` to `http://localhost:3000`. When callers reach the stack through the host gateway
   instead, point the origin at it:

   ```bash
   A2A_PUBLIC_URL=http://host.docker.internal:3000 docker compose up -d --force-recreate
   ```

   `A2A_EXTRA_HOSTS` overrides the mapping itself (default `host.docker.internal:host-gateway`); do not
   set it to an empty value.

## Deploy

Run these commands from this directory:

```bash
# 1. Static check: services, images, and no local build
#    The Vue demo console ships prebuilt in web/dist (committed); refresh with
#    `cd web && npm install && npm run build` only when editing web/src.
docker compose config --services
docker compose config --images
docker compose config | grep -nE '^[[:space:]]*build:' || true  # must print nothing

# 2. Pull the latest application images
docker compose pull
docker pull ariacompute/agent-dsh-sandbox:latest

# 3. Prepare the baseline dsh profile seed mounted read-only by agent-cloud
rm -rf dsh-plugin-seed dsh-plugins
mkdir -p dsh-plugins dsh-plugin-seed/profiles
docker run --rm --user "$(id -u):$(id -g)" \
  -v "$PWD/dsh-plugin-seed:/seed" \
  --entrypoint /opt/dsh/bin/dsh -e DSH_HOME=/seed/.baseline \
  ariacompute/agent-cloud:latest --profile sdk --dump-default-config >/dev/null
cp -R dsh-plugin-seed/.baseline/profiles/sdk dsh-plugin-seed/profiles/
rm -rf dsh-plugin-seed/.baseline
chmod -R a+rX dsh-plugin-seed dsh-plugins

# 4. Start everything (force-recreate so env_file changes take effect)
docker compose up -d --force-recreate

# If /var/run/docker.sock is not group 998 on your host:
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) docker compose up -d --force-recreate
```

`AGENTHUB_COOKIE_SECURE` decides whether the session cookie carries `Secure`; it is independent of
`AGENTHUB_PUBLIC_BASE_URL`. Keep it `false` while the instance must also be reachable from a browser
on `http://<host>:3500` (browsers drop a `Secure` cookie over plain HTTP, so login loops), and set it
`true` when every browser entry is HTTPS. This repository ships `false`; Compose reads it from the
shell or `.env`, not from `agenthub.env`.

## Offline / air-gapped installation

Build the bundle on an internet-connected host that has Docker Engine and Compose v2, then move it to
the intranet host. The target only needs Docker and Compose; the bundle does not ship the engine.

```bash
# Internet-connected host, from this directory
./offline/build-bundle.sh --arch amd64
# -> offline/dist/agenticops-offline-<version>-linux-amd64.tar.gz (+ .sha256)
```

Copy both files to the intranet host, verify the archive, unpack it and install as root:

```bash
sha256sum -c agenticops-offline-<version>-linux-amd64.tar.gz.sha256
tar xzf agenticops-offline-<version>-linux-amd64.tar.gz
cd agenticops-offline-<version>-linux-amd64
sudo ./install.sh
```

`install.sh` verifies `SHA256SUMS`, the CPU architecture, the Docker/Compose versions, free disk and
the published ports; imports `images/images.tar` and checks every image ID against
`images/manifest.tsv`; copies this compose file and the three env files into `/opt/agenticops`; writes
`.env` with `AGENTICOPS_PULL_POLICY=never`, the detected `DOCKER_GID`, `THINKING_FILTER_HOST` /
`THINKING_FILTER_PORT` and the public URLs; seeds the static `docker` CLI into
`agenticops_agenthub-files`; then starts the stack with
`docker compose up -d --force-recreate` and polls the three `/healthz` endpoints.

Useful options: `--dir <path>` (default `/opt/agenticops`), `--config-dir <path>` (prepared env
files), `--set KEY=VALUE` (repeatable), `--non-interactive`, `--skip-start`, `--skip-verify`,
`--skip-port-check`, `--dry-run`, `--upgrade`. Generated secrets are printed once. Re-configure later
with `sudo /opt/agenticops/configure.sh --dir /opt/agenticops`.

An offline upgrade unpacks the newer bundle and runs `sudo ./install.sh --upgrade`; it keeps the
existing env files, re-imports the images and recreates the containers.

Limits: the bundle arch must match the host; point `GATEWAY_BASE_URL` and `ARIA_WEB_SEARCH_URL` at
intranet services, because an internet gateway is unreachable; the minimal bundle has no browser or
egress-proxy images; an intranet TLS CA needs a bind mount for `DSH_CA_CERT` on `agent-cloud`; and
`deploy-demos.sh` needs npm/pip/git downloads, so it is not part of the offline path.

### External dsh plugins and agentskill skills

`build-bundle.sh` auto-discovers local `dsh` plugin bundles in `../agent/vendor/dsh-plugins`
(a prebuilt golden seed in `../agent/dist/dsh-plugin-seed` takes precedence) and the
`../agentskill` repo. Override with `--dsh-plugins-dir`, `--dsh-plugin-seed`,
`--dsh-plugin-specs`, `--dsh-plugin-pnpm`, `--agentskill-dir`, or opt out with
`--skip-dsh-plugins` / `--skip-agentskill`.

For `file:` bundles the golden `profiles/sdk` seed is prepared **on the connected build host**
inside `ariacompute/agent-cloud:latest` (which ships `dsh` and `offline_bundle.py`) with
`--network none`; registry specs in `--dsh-plugin-specs` require network and pnpm
(`--dsh-plugin-pnpm` / `DSH_PRIMARY_RUNTIME`). A baseline seed is shipped even when no plugins
are configured. `install.sh` installs `dsh-plugins/` and `dsh-plugin-seed/` into
`/opt/agenticops`, bind-mounted read-only into `agent-cloud` at `/opt/dsh-plugins` and
`DSH_PLUGIN_SEED`; boot loads the seed without runtime pnpm or network (ADR-0030,
`agent/docs/intranet-deployment.md` §3b).

`agentskill/skills` are installed both into `~/.ariacompute/skills` (the agent's
`AGENT_RSI_SKILLS_DIR`) and the `agenticops_agenthub-files` volume at
`/var/lib/agenthub/files/agentskill/skills`, with `agentskill/registry` and
`agentskill-register.sh` copied to `/opt/agenticops`. To register the skills in agenthub
offline, set `AGENTHUB_EMAIL`/`AGENTHUB_PASSWORD` (or `AGENTHUB_API_KEY`) and run:

```bash
sudo /opt/agenticops/agentskill-register.sh --dry-run
sudo /opt/agenticops/agentskill-register.sh
```

## Verify

```bash
docker compose ps
curl -fsS http://127.0.0.1:3000/healthz
curl -fsS http://127.0.0.1:3500/healthz
curl -fsS http://127.0.0.1:8080/healthz
curl -fsS http://127.0.0.1:8081/healthz
```

Expected result:

- `agent-cloud`, `agenthub`, `agentmem`, `demo-web` and the three database services are `running` (and `healthy`).
- `agenthub-files-init` shows `Exited (0)`; that is normal for a one-shot init container.
- All four `curl` commands return successfully (HTTP 200 with an empty/JSON health payload, or `ok` from `demo-web`).

Optional deeper probes:

```bash
curl -fsS -H "Authorization: Bearer $AGENT_CLOUD_API_KEY" http://127.0.0.1:3000/v1/governance/status
curl -fsS http://127.0.0.1:3000/.well-known/agent-card.json
```

`AGENT_CLOUD_API_KEY` is the value set in `agent.env`; while it is non-empty every `/v1/*` request
needs it (`Authorization: Bearer <key>`), so a bare `curl` gets `401` and `-f` turns that into exit
code `22`. Export it first, e.g. `export AGENT_CLOUD_API_KEY=$(grep -E '^AGENT_CLOUD_API_KEY=' agent.env | cut -d= -f2-)`.

Follow logs with:

```bash
docker compose logs -f agent-cloud agenthub agentmem
```

## Example demos

`deploy-demos.sh` is a host-side one-click helper: it deploys one CLI, one MCP server, one skill and one A2A agent demo, then registers six resources through the agenthub API. It does **not** change `docker-compose.yml`, any `.env` file or any other configuration. The skill is made visible to the container by copying it into the existing `agenthub-files` volume at runtime.

```bash
export AGENTHUB_EXAMPLE_API_KEY='<your-gateway-key>'  # or set it in agenthub.env; never echoed
# Optional: --model-id <id> and --api-base <url> override env / agenthub.env values.
./deploy-demos.sh --dry-run  # print the resolved plan only
./deploy-demos.sh start
./deploy-demos.sh status
./deploy-demos.sh smoke
./deploy-demos.sh stop  # stops local demos; registry records are kept
```

Prerequisites: a running compose stack; `git`, `npx`, `python3`, `curl` and `docker` on the host. The script is self-contained — it embeds the four deployment recipes and all six resource payloads. `AGENTHUB_SESSION_TOKEN` can replace the API login; `--agenttest-url` overrides the remote agent URL and `--agenttest-card-url` overrides the card URL that `/probe` fetches from inside `agenthub`. The google-adk gateway agent is configured with `--model-id`, `--api-base` and `--api-key`; the first two also read `AGENTHUB_EXAMPLE_MODEL_ID` and `AGENTHUB_EXAMPLE_API_BASE` from the environment or `agenthub.env`, with flags winning over exports and exports over the file. The LiteLLM provider prefix is fixed to `openai/`, so `AGENTHUB_EXAMPLE_MODEL_ID` is the only model setting. `--api-base` must include the version path (e.g. `https://dashscope.aliyuncs.com/compatible-mode/v1`): LiteLLM appends `/chat/completions`, so a bare origin returns 404. The key follows the same layering (`--api-key`, then the environment, then `agenthub.env`) but is never written to disk or echoed. The agent runs on the host and inherits the host shell's `HTTP(S)_PROXY`; the gateway host is appended to `NO_PROXY`/`no_proxy` for the agent process so LiteLLM's aiohttp client reaches the gateway directly instead of tunneling through a host-loopback proxy that can reset the TLS handshake (`litellm.InternalServerError ... OpenAIException - Connection error`). Set `AGENT_GATEWAY_NO_PROXY=0` to keep proxying the gateway host.

| Kind | Local demo | Registered endpoint |
| --- | --- | --- |
| CLI | `echo` (coreutils binary in the sandbox image and in the server allowlist) | no endpoint; command `echo` |
| MCP | filesystem bridge on `0.0.0.0:8002` | `http://host.docker.internal:8002/mcp/filesystem`, with matching `egress_allowlist` |
| Skill | `anthropics-pdf` checkout under `$HOME/.local/share/agenticops-demos/skills` | `file:///var/lib/agenthub/files/demo-skills/pdf` (copied into the existing volume with `docker cp`) |
| Agent | google-adk gateway variant on `0.0.0.0:8001` | `http://host.docker.internal:8001`, Agent Card advertised as `http://host.docker.internal:8001/.well-known/agent-card.json` |
| Agent (remote) | **none** — `agenttest` is already deployed | `https://agenttest.ariacompute.com`; A2A calls use the card's public URL, but `/probe` fetches `http://host.docker.internal:3000/.well-known/agent-card.json` from inside `agenthub` (override with `--agenttest-card-url`) so the probe does not depend on the public tunnel |
| MCP (knowledge) | **none** — talks directly to the in-stack agentmem | `http://agentmem:8080/mcp` (`agenticops-demo-mcp-agentmem`, 18 read/write tools; the Bearer token stays in the agenthub process environment) |

The six records use namespace `agenticops-demo`, with ids `agenticops-demo-cli-echo`, `agenticops-demo-mcp-filesystem`, `agenticops-demo-skill-anthropics-pdf`, `agenticops-demo-agent-google-adk`, `agenticops-demo-agenttest` and `agenticops-demo-mcp-agentmem`. Re-running `start` updates them in place (POST, then PUT when the record exists) and removes the earlier `agenticops-demo-cli-modelscope` record if present. `start` only registers when all four local deployments succeeded; `stop` never unregisters.

Caveats: the `0.0.0.0` binds are for the container-to-host path only and are reachable from the LAN — keep them firewalled. The gateway key is passed to the agent process environment only, from `--api-key`, an exported `AGENTHUB_EXAMPLE_API_KEY` or `agenthub.env`; it is never written to a file, and a key on the command line is visible in `ps`. The skill copy lives in the named volume, so it survives container restarts but must be recreated if the volume is deleted. `agenttest` is registry-only: this script does not deploy it or rebuild a tunnel. Its `/probe` fetches the local in-stack agent-cloud card by default (`--agenttest-card-url`), so the health check does not depend on the public tunnel — only real A2A calls do, because the card advertises the public URL. The script's own reachability check runs on the host against that public URL, while `/probe` runs inside `agenthub` against the local card, so the two intentionally measure different things: `warning: ... card is not reachable` only means A2A calls may fail over a broken tunnel, not that the probe will be unhealthy. `resource_unreachable` from a probe means the container got no HTTP answer from the configured card URL; with the default local card this points at agent-cloud itself. The CLI probe runs `echo` inside the default sandbox image and is expected to be healthy. First-run downloads (npx, pip, git clone) can take several minutes.

## agentmem knowledge MCP over A2A

The `agenticops-demo-mcp-agentmem` record exposes all 18 agentmem tools (13 read, 5 write) through
agenthub's MCP connector. An agent invoked through agenthub A2A receives the binding in
`message.metadata["agenthub.distribution"]["mcp"]`, then calls tools as `hub__<resource>__<tool>`;
agenthub resolves those to explicit `mcpTool`/`mcpArgs` calls:

```text
caller → agenthub /a2a (resourceId=agenttest)
       → agent-cloud /a2a (MCP binding in message.metadata["agenthub.distribution"])
       → agent tool hub__<agentmem>__<tool>
       → agenthub /a2a (metadata.mcpTool / mcpArgs)
       → agenthub MCP connector → http://agentmem:8080/mcp (Bearer)
```

Network and credentials:

- Compose adds `agentmem` to `agenthub-edge`, so agenthub reaches MCP through Docker DNS
  `agentmem:8080`; the resource's `egress_allowlist` permits that hostname. The agent is on a
  different network and calls back to agenthub through `host.docker.internal:3500`.
- `AGENTMEM_MCP_TOKEN` in `agenthub.env` is the raw agenthub integration token (the shipped template
  leaves it commented); `AGENTMEM_AUTH_TOKENS` in `agentmem.env` stores only digests. That array
  needs **two** entries — the console token and the digest of `AGENTMEM_MCP_TOKEN`, both with
  `subject: "console"`. `offline/configure.sh` generates both random tokens, writes both digests,
  and uncomments and sets `AGENTMEM_MCP_TOKEN` in `agenthub.env`; `deploy-demos.sh start` then works
  without manual token edits. A manual setup must add the second digest, for example
  `printf %s 'agentmem-agenticops-local-token' | sha256sum` =
  `7500959ca0ef47bda2ec407bef7a25e62546a032a43982b94e020d9f5bd7b709`. With only the console entry
  agenthub's MCP connector gets 401 from `agentmem:8080/mcp`, and the record probes `degraded`.
  Both entries use `subject: "console"` so private knowledge written by the agent is readable by
  the console and vice versa. Regenerate a digest whenever its token changes.
- `deploy-demos.sh` creates an agenthub API key with `resources:read` / `tasks:read` /
  `tasks:write`, grants that key's user write access to `agenticops-demo-mcp-agentmem` (a restricted
  record otherwise looks like 404 to the key, so the agent discovers no tools), and writes the
  key to `/app/.aria/credentials/agenthub.key` inside agent-cloud. The agent reads it on demand
  without a restart. The `agenttest` record keeps the agent's A2A key in the agenthub process
  environment through `credential_env=AGENT_REAL_A2A_KEY`.

Writes go through the agent approval seam: `read_only` does not register write tools, stricter
presets park the task on `input-required` until approval, and `danger_full_access` approves
immediately. Use `GET /api/resources/agenticops-demo-mcp-agentmem/mcp/tools` to inspect the effective
tool list (write tools require `AGENTMEM_MCP_WRITE=true`).

## Ubuntu RCA simulation & cases

`ubuntu-rca/` adds a reproducible Ubuntu fault-injection target and 14 root-cause
analysis cases. `catalog.json` is the single source of truth for the static
OKF knowledge nodes (`demo/agentmem-bundle/ubuntu-*.md`), the A2A cases
(`ubuntu-rca/cases/*.json`) and the target injection specs. The four agentskill
manuals (`fault-scoping`, `joint-diagnosis`, `report-draft`, `knowledge-qa`) are
reused unchanged; all fault writes and telemetry ingestion are done by the
harness, while the RCA agent only uses the 7 read-only AgentMem MCP tools.

| Category | Scenarios |
| --- | --- |
| CPU & load | `ubuntu-cpu-load`, `ubuntu-cpu-softirq` |
| Memory & OOM | `ubuntu-mem-oom`, `ubuntu-mem-swap` |
| Disk & I/O | `ubuntu-disk-full`, `ubuntu-disk-inode`, `ubuntu-io-iowait` |
| Network & services | `ubuntu-net-ports`, `ubuntu-sys-systemd` |
| System software | `ubuntu-sw-db`, `ubuntu-sw-mq`, `ubuntu-sw-web`, `ubuntu-sw-container`, `ubuntu-sw-local-app` |

Generate/check the static corpus and run the chain against the seeded bundle:

```bash
python3 ubuntu-rca/generate.py
python3 ubuntu-rca/generate.py --check
./deploy-demos.sh start
AGENTHUB_SKILL_AGENT=agenttest ./offline/agentskill-register.sh
./ubuntu-rca/run.sh --static --case ubuntu-cpu-load
```

Live mode builds and starts an isolated `ubuntu:22.04` target on its own Docker
bridge (`agenticops-ubuntu-rca-net`, never on `agenthub-edge`), capped at 2 CPUs /
1 GiB RAM / 256 pids with no host sudo and no privileged mode. For each case it
injects a fault, collects real `/proc`, `df`, `iostat`, `ss`, `syslog` and app
telemetry, writes the samples into agentmem via its HTTP write API, invokes
`POST /a2a` with `resourceId=agenticops-demo-agenttest`, asserts the four-element
RCA contract plus evidence refs, then cleans up the fault and purges the live
nodes:

```bash
./ubuntu-rca/simulate.sh start
./ubuntu-rca/simulate.sh status
./ubuntu-rca/run.sh --live --case ubuntu-cpu-load
./ubuntu-rca/run.sh --live --category disk
./ubuntu-rca/run.sh --live --all
./ubuntu-rca/collect.py --purge <run-id>
./ubuntu-rca/simulate.sh stop
```

Use `--dry-run` before any run, `--stream` for `message/stream` (SSE),
`--report <path>` for a JSON report, and `--keep-evidence` to retain telemetry
and agentmem nodes. `simulate.sh --allow-caps` enables `CAP_SYS_ADMIN` /
`CAP_NET_ADMIN` for loop-mount, swap and traffic-control scenarios; on WSL2,
where loop mounts are blocked, disk and inode scenarios use a bounded
user-space fallback that still produces ENOSPC evidence without filling the
host disk. `agenttest` is registry-only: live A2A uses the in-stack card URL
(`A2A_PUBLIC_URL=http://agent-cloud:3000`, allowed by `egress_allowlist`),
`AGENT_REAL_A2A_KEY` and the model gateway key. Sending those long synchronous
`message/send` calls through the public Cloudflare tunnel cuts them off at
~120s as `-32007 resource_unreachable`, so keep the advertised URL in-stack.

## Server topology graph example

`server-topology/` provides a generic datacenter topology example: 2 core switches,
4 access switches, 4 racks, 8 physical servers and 6 business services (24 nodes,
37 edges). `server-topology/catalog.json` is the single source of truth for three
outputs that share the same concept IDs (`topology/...`) and typed relations:

- OKF graph documents in `demo/agentmem-bundle/topology/*.md` (plus `topology/overview.md` with a Mermaid flowchart), seeded into agentmem by `deploy-demos.sh start`;
- `server-topology/server-topology.svg` and `server-topology/server-topology.html`, a monochrome layered visualisation (core → access → rack → server → service) with clickable node properties;
- `/topology/catalog.json` served by `demo-web` to the Vue demo frontend.

`demo/agentmem-bundle/ontology.md` and `ubuntu-rca/generate.py` (`NODE_TYPES` / `EDGE_TYPES`, drift
guard at `ubuntu-rca/generate.py:407`) declare the node types `switch`, `rack`, `server`, `service`
and the edge types `uplinks_to` (switch→switch), `connected_to` (switch→server), `mounted_in`
(server→rack), `hosts` (server→service), `depends_on` (service→service). `deploy-demos.sh` checks
answerability for `核心交换机 接入交换机 机架 服务器 拓扑` after seeding.

```bash
python3 server-topology/generate.py
python3 server-topology/generate.py --check
python3 ubuntu-rca/generate.py --check
./deploy-demos.sh start
```

View the graph at `https://agentmemtest.ariacompute.com/?view=graph`, or open
`server-topology/server-topology.html` / `server-topology/server-topology.svg` for the layered drawing.
The seeded graph is also visible locally at `http://127.0.0.1:8080/?view=graph`.

## Web demo

`web/` is a Vue 3 + Vite demo console styled after `agenthub/web` (monochrome
black/white/grey, shared Aria Compute `BrandMark` page logo and
`favicon.svg` / `favicon-dark.svg` browser tab icons). It is served by `demo-web`
(`nginx:alpine`) from the committed prebuilt `web/dist` with no local image build,
and published at `https://agenticops.ariacompute.com` via Cloudflare Tunnel.

- **AgentHub 对话**: log in with `POST /api/auth/login` (or an `ahk_` API key), pick a resource from `GET /api/resources`, then send a prompt plus file attachments via `POST /a2a` `message/stream` (SSE; inline base64 file parts, 1 MiB body cap, ~700 KiB raw files). Larger files can be staged with `POST /api/files` and referenced by ID in the prompt.

  File attachments have two independent lifetimes. **Shared files** uploaded via `POST /api/files` live in `shared_files` (metadata) and the `agenthub-files` volume (`AGENTHUB_FILES_STORE=local`, `/var/lib/agenthub/files`); they are removed only by explicit `DELETE /api/files/{id}` (row first, then bytes), with no TTL. When an A2A `file` part (inline base64 or a local `/api/files/{id}` reference) is decoded by `agent-cloud`, `SandboxTransport::stage_files` uploads it as a tar into the session volume `/aria/session/cwd` before the `prompt`, creating a **staged sandbox copy**. The agenthub dsh reclaim scheduler (`AGENTHUB_DSH_RECLAIM_INTERVAL_SEC=60`) and the `agent-cloud` local scan (`DSH_RECLAIM_INTERVAL_SEC=300`) destroy only labelled session containers and volumes: staged copies disappear with the sandbox, while the original shared files in agenthub remain.
- **AgentMem 拓扑图**: loads `/topology/catalog.json`, renders the layered SVG, and writes nodes/edges with `PUT /v1/graph/node` and `POST /v1/graph/edges` using a Bearer token entered in the UI. Writes are two-phase (all nodes first, then grouped edges) to avoid `dangling_edge` warnings, and read back `GET /v1/graph`, `/v1/graph/node` and `/v1/graph/neighbors`.

Both public API domains omit CORS headers (agentmem also returns `403 origin not allowed`
for foreign origins), so `demo-web` joins `agenthub-edge` and reverse-proxies
`/agenthub/*` → `http://agenthub:3500` and `/agentmem/*` → `http://agentmem:8080`
with `Origin` cleared, avoiding the public Cloudflare domains and their timeouts.
Credentials live only in the browser's `sessionStorage` and are never baked into `web/dist`.

```bash
cd web
npm install
npm run build  # refresh web/dist only when editing web/src
npm run dev    # local dev on http://127.0.0.1:5173
```

Locally open `http://127.0.0.1:8081/` (or `https://agenticops.ariacompute.com/` after
Cloudflare Tunnel setup). The demo sends A2A requests with `message/stream` (SSE) so
response headers arrive immediately and long tasks do not hit Cloudflare's 100s origin
timeout (`HTTP 524`); `demo-web` keeps `proxy_buffering off` with a 3600s read timeout.

## Expose AgenticOps with Cloudflare Tunnel

[cloudflared](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/) keeps
only outbound connections to Cloudflare, so the AgenticOps host needs no public IP, inbound port or
firewall rule. Cloudflare terminates TLS and routes each hostname to the internal `3500` (agenthub),
`3000` (agent-cloud) or `8080` (agentmem) service, as in the Tailscale section below. Without a
Cloudflare Access policy the edge adds no authentication, so each service keeps its own.

| Public hostname | Local upstream |
| --- | --- |
| `agenthubtest.ariacompute.com` | `http://127.0.0.1:3500` |
| `agenttest.ariacompute.com` | `http://127.0.0.1:3000` |
| `agentmemtest.ariacompute.com` | `http://127.0.0.1:8080` |
| `agenticops.ariacompute.com` | `http://127.0.0.1:8081` |

1. On the **AgenticOps host**, install `cloudflared`. The host only needs outbound access to
   Cloudflare (UDP/TCP `7844` carries the tunnel):

```bash
curl -fsSLO https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64.deb
sudo dpkg -i cloudflared-linux-amd64.deb
cloudflared --version
```

2. Log in to the Cloudflare account that holds `ariacompute.com`, create the tunnel and create the
   three DNS records. `tunnel route dns` writes a proxied `CNAME` to `<TUNNEL-UUID>.cfargotunnel.com`,
   so delete any existing `A`/`AAAA`/`CNAME` record for these names first. `tunnel login` opens a
   browser; on a headless host, copy `~/.cloudflared/cert.pem` from the machine where it ran.

```bash
cloudflared tunnel login
cloudflared tunnel create agenticops
cloudflared tunnel route dns agenticops agenthubtest.ariacompute.com
cloudflared tunnel route dns agenticops agenttest.ariacompute.com
cloudflared tunnel route dns agenticops agentmemtest.ariacompute.com
cloudflared tunnel route dns agenticops agenticops.ariacompute.com
```

`tunnel create` prints the tunnel UUID and writes `~/.cloudflared/<TUNNEL-UUID>.json`; both are
needed in the next step.

3. Write `/etc/cloudflared/config.yml`. Ingress rules are matched top to bottom, and the trailing
   `http_status: 404` catch-all is required — `cloudflared` refuses to start without it:

```yaml
tunnel: <TUNNEL-UUID>
credentials-file: /etc/cloudflared/<TUNNEL-UUID>.json
ingress:
  - hostname: agenthubtest.ariacompute.com
    service: http://127.0.0.1:3500
  - hostname: agenttest.ariacompute.com
    service: http://127.0.0.1:3000
  - hostname: agentmemtest.ariacompute.com
    service: http://127.0.0.1:8080
  - hostname: agenticops.ariacompute.com
    service: http://127.0.0.1:8081
  - service: http_status:404
```

```bash
sudo mkdir -p /etc/cloudflared
sudo cp ~/.cloudflared/<TUNNEL-UUID>.json ~/.cloudflared/cert.pem /etc/cloudflared/
sudo chmod 0600 /etc/cloudflared/<TUNNEL-UUID>.json /etc/cloudflared/cert.pem
sudo cloudflared --config /etc/cloudflared/config.yml service install
```

4. Start the service and follow the logs:

```bash
sudo systemctl enable --now cloudflared
sudo journalctl -u cloudflared -f
```

`Registered tunnel connection` in the logs means the tunnel is up; after editing
`/etc/cloudflared/config.yml`, run `sudo systemctl restart cloudflared`. On WSL2 hosts also set the
transport protocol as described in "WSL2: fixing intermittent external access" below — the default
QUIC/UDP tends to flap on WSL2 networking.

5. Point the stack at the public domains and recreate it so session cookies, the `A2A` card and CORS
   use HTTPS domains. These four values are Compose interpolation values, so pass them on the command
   line (or in an untracked `.env`); the literals in the env files are shadowed under
   Compose. TLS ends at Cloudflare, so a browser on the hostname is already on HTTPS:
   `AGENTHUB_COOKIE_SECURE=true` is right when the tunnel is the only way in, and `false` only while
   the host-local `http://<host>:3500` must stay usable from a browser:

```bash
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) \
A2A_PUBLIC_URL=https://agenttest.ariacompute.com \
AGENTHUB_PUBLIC_BASE_URL=https://agenthubtest.ariacompute.com \
AGENTHUB_COOKIE_SECURE=true \
AGENTMEM_ALLOWED_ORIGINS=https://agentmemtest.ariacompute.com \
  docker compose up -d --force-recreate
```

Leave `A2A_EXTRA_HOSTS` unset: nothing on the documented tunnel path resolves the host gateway, so
the default `host.docker.internal:host-gateway` mapping is unused (Compose rejects an empty value
for it).

6. Open `https://agentmemtest.ariacompute.com/`, choose **API docs**, expand any endpoint and paste
   the `agentmem API token` printed by `configure.sh` (`/opt/agenticops/configure.sh` after install,
   `offline/configure.sh` in the source tree) into **Access token**. The graph and backup views have
   no token field of their own; they reuse this session token. It lives only in the current tab's
   `sessionStorage` (`agentmem.token`), so a new tab or a different origin must enter it again. If
   the token was lost, rerun
   `sudo /opt/agenticops/configure.sh --dir /opt/agenticops --regenerate-secrets` and save the newly
   printed token (the old one stops working). Do not put a Cloudflare Access cookie
   policy on this hostname: the console fetches with `credentials: 'omit'` and agentmem only reads
   `Authorization: Bearer`, never CF identity headers.

7. Verify the three domains from the public network (`/v1/governance/status` needs the
   `AGENT_CLOUD_API_KEY` value from `agent.env`):

```bash
curl -fsS https://agenthubtest.ariacompute.com/healthz
curl -fsS -H "Authorization: Bearer $AGENT_CLOUD_API_KEY" https://agenttest.ariacompute.com/v1/governance/status
curl -fsS https://agentmemtest.ariacompute.com/healthz
curl -fsS https://agenticops.ariacompute.com/healthz
```

Then browse `https://agenthubtest.ariacompute.com/`, `https://agentmemtest.ariacompute.com/` and
`https://agenticops.ariacompute.com/` (the Vue demo console).

### WSL2: fixing intermittent external access

On WSL2, `cloudflared`'s default QUIC transport (UDP `7844`) is disrupted by the host network/NAT:
the logs show `write udp [::]:...-><CF edge>:7844: sendmsg: network is unreachable` every few seconds
to minutes as the four edge connections terminate and reconnect in turn. Requests landing in a
reconnect window fail in the browser while the local services stay healthy. WSL2's IPv6 (e.g. a
`deprecated` `240e:` address) is unreliable too, so the edge is pinned to IPv4 as well.

1. Confirm the symptom first:

```bash
sudo journalctl -u cloudflared --since "2 hours ago" --no-pager | grep -c "network is unreachable"
sudo journalctl -u cloudflared --no-pager | grep "Registered tunnel connection" | tail -4
```

A count well above zero plus `protocol=quic` in the registration lines means QUIC/UDP is flapping.
Verify the origins with `curl --noproxy '*' http://127.0.0.1:3500/healthz` (likewise `8080`, `3000`):
an `HTTP_PROXY` in the host shell (e.g. Clash at `http://127.0.0.1:7897`) makes a curl without
`--noproxy '*'` return 502 for loopback, which is a proxy artifact, not a service failure.

2. Back up the file, then add two lines at the top of the `/etc/cloudflared/config.yml` from step 3
   to force HTTP/2 over TCP and pin the edge to IPv4:

```bash
sudo cp /etc/cloudflared/config.yml /etc/cloudflared/config.yml.bak
```

```yaml
protocol: http2
edge-ip-version: "4"
tunnel: <TUNNEL-UUID>
credentials-file: /etc/cloudflared/<TUNNEL-UUID>.json
ingress:
  - hostname: agenthubtest.ariacompute.com
    service: http://127.0.0.1:3500
  - hostname: agenttest.ariacompute.com
    service: http://127.0.0.1:3000
  - hostname: agentmemtest.ariacompute.com
    service: http://127.0.0.1:8080
  - service: http_status:404
```

`edge-ip-version` must be the quoted string `"4"`; a bare `4` fails with
`expected string found int`. Do not change the `127.0.0.1` upstreams: `cloudflared` and the Compose
stack are in the same WSL2, so loopback is the correct upstream, and agentmem listening only on
`127.0.0.1:8080` is fine. Before switching, confirm outbound TCP `7844` is reachable, e.g.
`timeout 5 bash -c 'cat < /dev/null > /dev/tcp/198.41.200.43/7844'`.

3. Restart and verify:

```bash
sudo systemctl restart cloudflared
sudo journalctl -u cloudflared -f
```

Four `Registered tunnel connection ... protocol=http2` lines with no further
`network is unreachable` mean the tunnel is stable. Then hammer the public endpoints; every response
must be `200`:

```bash
for i in $(seq 1 30); do
  printf "%s " "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 https://agenthubtest.ariacompute.com/healthz)"
  printf "%s\n" "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 https://agentmemtest.ariacompute.com/healthz)"
done
```

After ten minutes, confirm the error count is zero:

```bash
sudo journalctl -u cloudflared --since "10 min ago" | grep -c "network is unreachable"
```

To roll back: `sudo cp /etc/cloudflared/config.yml.bak /etc/cloudflared/config.yml && sudo systemctl restart cloudflared`.

## Expose AgenticOps with tailcat

[aria-tailcat](https://github.com/ariacompute/tailcat) deploys the server side of
[tailcat](https://github.com/tailscale/tailcat) on the AgenticOps host. It prints a `tcp...` address;
a peer on any machine with DERP access connects to that address and reaches the internal AgenticOps
service directly — no public IP, public host or inbound firewall rule is needed. Tailcat is an L4
WireGuard/DERP tunnel: it provides no HTTPS, hostname routing or TLS termination.

1. On the **AgenticOps host**, install the launcher and forward the service port. Example for
   `agenthub` on `3500`:

```bash
sudo dpkg -i aria-tailcat_*.deb
sudo apt-get install -f
sudoedit /etc/aria-tailcat/config.yaml
```

```yaml
serve:
  mode: forward
  forward: "3500"
  full_address: true
  allow: []
  psk: true
```

```bash
sudo systemctl enable --now aria-tailcat
sudo journalctl -u aria-tailcat -f
```

Look for `aria-tailcat: serving tailcat address: tcp...` in the logs and copy the address verbatim.
Repeat the same setup for `3000` (agent-cloud) or `8080` (agentmem) if needed; `8080` is published on
`127.0.0.1` only, so `serve` must run on the same host to reach it.

2. On the **accessing machine**, install the upstream `tailcat` CLI (replace `linux_amd64` with
   `linux_arm64` / `linux_armv7` as needed; see the [install guide](https://github.com/tailscale/tailcat/blob/main/INSTALL.md)):

```bash
TAILCAT_VERSION=0.8.0
ARCH=amd64
curl -fsSLO "https://github.com/tailscale/tailcat/releases/download/v${TAILCAT_VERSION}/tailcat_${TAILCAT_VERSION}_linux_${ARCH}.tar.gz"
tar -xzf "tailcat_${TAILCAT_VERSION}_linux_${ARCH}.tar.gz"
sudo install -m 0755 tailcat /usr/local/bin/tailcat
tailcat version
```

Then open a local listener through the tunnel and keep it running:

```bash
tailcat ping --timeout=15s <tcp-address>
tailcat forward <tcp-address> 18080:3500
curl -fsS http://127.0.0.1:18080/healthz
```

Browse `http://127.0.0.1:18080/`; the shipped `AGENTHUB_COOKIE_SECURE=false` keeps the session cookie
usable over plain HTTP, so signing in through this port works as-is (the note below).
`tailcat forward` binds to `127.0.0.1` by default, so nothing is exposed to the local network.

3. If a reverse proxy on the accessing machine publishes the forwarded port, point the stack at the
   origin the proxy serves. These four values are Compose interpolation values, so pass them on the
   command line (or in an untracked `.env`); the env-file literals are shadowed. Replace the
   hostnames with the ones the proxy actually serves:

```bash
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) \
A2A_PUBLIC_URL=https://agenttest.ariacompute.com \
AGENTHUB_PUBLIC_BASE_URL=https://agenthubtest.ariacompute.com \
AGENTHUB_COOKIE_SECURE=true \
AGENTMEM_ALLOWED_ORIGINS=https://agentmemtest.ariacompute.com \
  docker compose up -d --force-recreate
```

Keep `AGENTHUB_COOKIE_SECURE=true` only when the proxy terminates TLS; with a plain-HTTP proxy use
`http://` origins and `AGENTHUB_COOKIE_SECURE=false`. Browsing the forwarded `http://127.0.0.1:18080`
directly needs no override.

> The `tcp...` address is a credential: anyone who has it can connect. Never commit it or paste it
> into a public channel. `allow: []` means any peer with the address is accepted; for stricter
> control, generate a client nodekey with `tailcat genkey --client --key=client-default` and add it
> to `/etc/aria-tailcat/config.yaml` under `allow:`. WireGuard PSKs are included by default — do not
> disable them. Both peers need outbound access to a DERP map (`https://tailcat.dev/derpmap.json` by
> default); `full_address: true` embeds the DERP info so the client does not need to fetch the map.
>
> Keep `AGENTHUB_COOKIE_SECURE=false` while the forwarded `http://127.0.0.1:18080` is used directly (a
> `Secure` cookie is dropped over plain HTTP); `true` is right once the accessing machine terminates
> TLS and only `https://` is used.
>
> `A2A_EXTRA_HOSTS` stays at its default `host.docker.internal:host-gateway`; the documented tailcat
> flow never resolves the host gateway, so it needs no override.

To stop access:

```bash
sudo systemctl disable --now aria-tailcat
```

On the accessing machine, press Ctrl-C in the `tailcat forward` terminal to close the local listener.

## Expose AgenticOps with Tailscale

[aria-tailscale](https://github.com/ariacompute/tailscale) runs a Host-based reverse proxy on
the AgenticOps host using [Tailscale Funnel](https://tailscale.com/kb/1223/funnel). Public HTTPS
requests are routed by the `Host` header to the internal `3000` (agent-cloud), `3500` (agenthub)
or `8080` (agentmem) service. No public IP or inbound firewall rule is needed; Tailscale issues
the TLS certificate. The Funnel node performs no authentication: unknown hosts return `404`, and
each service remains responsible for its own auth.

1. Complete the preparation in the Tailscale admin console:

   - **Settings → HTTPS → Enable HTTPS**, and grant Funnel to the node running aria-tailscale
     (**Machines → node → Funnel**, or add `funnel` to the top-level `nodeAttrs` in the ACL policy).
   - For a custom domain, add it under **DNS → Custom domains** and point a `CNAME` record at
     `ariacompute-funnel.<tailnet>.ts.net`; Tailscale issues and renews the certificate.
   - Generate a `Reusable`, non-`Ephemeral` auth key under **Settings → Keys → Authentication keys**.

2. On the **AgenticOps host**, download and install the Debian package, write the auth key to
   `/etc/aria-tailscale/ts_authkey` (`sudo chmod 0600 /etc/aria-tailscale/ts_authkey`), then configure
   `/etc/default/aria-tailscale` and the routes. Debian flags override YAML, so changing only `listen`
   in `/etc/aria-tailscale/config.yaml` has no effect.

```bash
ARIA_TAILSCALE_VERSION=1.1.1
curl -fsSLO "https://github.com/ariacompute/tailscale/releases/download/v${ARIA_TAILSCALE_VERSION}/aria-tailscale_${ARIA_TAILSCALE_VERSION}_amd64.deb"
sudo dpkg -i aria-tailscale_${ARIA_TAILSCALE_VERSION}_amd64.deb
sudo apt-get install -f
sudoedit /etc/default/aria-tailscale
sudoedit /etc/aria-tailscale/config.yaml
```

```dotenv
ARIA_TAILSCALE_LISTEN=:443
TS_AUTHKEY_FILE=/etc/aria-tailscale/ts_authkey
```

```yaml
tailscale: funnel
listen: ":443"
hostname: ariacompute-funnel
state_dir: /var/lib/aria-tailscale/tsnet
routes:
  - host: agenthubtest.ariacompute.com
    upstream: http://127.0.0.1:3500
  - host: agenttest.ariacompute.com
    upstream: http://127.0.0.1:3000
  - host: agentmemtest.ariacompute.com
    upstream: http://127.0.0.1:8080
```

`ARIA_TAILSCALE_LISTEN=:443` and `listen: ":443"` avoid the `8787` port already used by AgenticOps;
the default `:8787` also opens an extra local listener on `8787` and conflicts with `agent-cloud`.
To expose only agenthub, keep just the `agenthubtest.ariacompute.com` route.

```bash
sudo systemctl enable --now aria-tailscale
sudo journalctl -u aria-tailscale -f
```

`aria-tailscale on Tailscale: https://...` in the logs confirms the node joined; after changing ACLs
or node attributes run `sudo systemctl restart aria-tailscale` (propagation can take a few seconds).

3. Point the stack at the public domains and recreate it so session cookies, the `A2A` card and CORS
   use HTTPS domains. These four values are Compose interpolation values, so pass them on the command
   line (or in an untracked `.env`). Funnel terminates TLS, so
   `AGENTHUB_COOKIE_SECURE=true` is right when the Funnel hostnames are the only browser entry; use
   `false` only if the host-local plain-HTTP port must keep working:

```bash
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock) \
A2A_PUBLIC_URL=https://agenttest.ariacompute.com \
AGENTHUB_PUBLIC_BASE_URL=https://agenthubtest.ariacompute.com \
AGENTHUB_COOKIE_SECURE=true \
AGENTMEM_ALLOWED_ORIGINS=https://agentmemtest.ariacompute.com \
  docker compose up -d --force-recreate
```

Leave `A2A_EXTRA_HOSTS` unset: nothing on the documented Funnel path resolves the host gateway, so
the default `host.docker.internal:host-gateway` mapping is unused (Compose rejects an empty value
for it).

4. Verify the three domains from the public network (if DNS has not propagated yet, point a
   `curl -H 'Host: agenthubtest.ariacompute.com' https://<funnel-host>/healthz` at the Funnel host instead;
   `/v1/governance/status` needs the `AGENT_CLOUD_API_KEY` value from `agent.env`):

```bash
curl -fsS https://agenthubtest.ariacompute.com/healthz
curl -fsS -H "Authorization: Bearer $AGENT_CLOUD_API_KEY" https://agenttest.ariacompute.com/v1/governance/status
curl -fsS https://agentmemtest.ariacompute.com/healthz
```

Then browse `https://agenthubtest.ariacompute.com/`. agentmem listens on `127.0.0.1` only, but the proxy runs on
the same host as AgenticOps, so forwarding to `http://127.0.0.1:8080` works.

> `aria-tailscale` routes by Host only and adds no authentication; unknown hosts return `404`. Never
> commit the auth key or pass it with `--auth-key` (visible in `ps` / `/proc`); the key can be removed
> after joining because the identity persists in `/var/lib/aria-tailscale/tsnet`. The session cookie
> carries `Secure` only when `AGENTHUB_COOKIE_SECURE=true`; keep it on when the only entry is HTTPS.

To stop access:

```bash
sudo systemctl disable --now aria-tailscale
```

## Operations

```bash
# Refresh latest images and recreate all containers
docker compose pull
docker compose up -d --force-recreate

# After editing any env file, always recreate
docker compose up -d --force-recreate

# Stop without deleting data
docker compose down

# Delete data as well (destructive: drops all named volumes)
docker compose down -v
```

`docker compose down -v` removes all PostgreSQL data, credentials, backups and shared files. Use it
only when you intentionally want a clean slate.

## Feishu cloud document update

The deployment record is maintained in the Feishu cloud document:
<https://ariacompute.feishu.cn/file/HWZBbzCPNo793xxskS2c9h0jnnh>.

```bash
export FEISHU_APP_ID=cli_ab840e30f6f89cfa
export FEISHU_APP_SECRET=<app secret from Feishu developer console>
export FEISHU_FILE_TOKEN=HWZBbzCPNo793xxskS2c9h0jnnh
# Open the parent folder in Feishu and copy the token from
# https://ariacompute.feishu.cn/drive/folder/<folder-token>
export FEISHU_FOLDER_TOKEN=<parent-folder-token>
export FEISHU_DOC=./AgenticOps.pptx
```

Required app permissions: **View, comment, edit, and manage all files in My Space** or
**Upload/download files to My Space**. The app must also have edit access to the parent folder,
otherwise the upload returns `1061004`.

Get a `tenant_access_token`, back up the current file, then overwrite it:

```bash
# 1. tenant_access_token (valid for 2 hours; jq is required)
TOKEN=$(curl -fsS -X POST 'https://open.feishu.cn/open-apis/auth/v3/tenant_access_token/internal' \
  -H 'Content-Type: application/json; charset=utf-8' \
  -d "{\"app_id\":\"$FEISHU_APP_ID\",\"app_secret\":\"$FEISHU_APP_SECRET\"}" \
  | jq -r '.tenant_access_token')
test -n "$TOKEN" && test "$TOKEN" != null

# 2. Download the current version as a backup
curl -fL -H "Authorization: Bearer $TOKEN" \
  "https://open.feishu.cn/open-apis/drive/v1/files/$FEISHU_FILE_TOKEN/download" \
  -o /tmp/AgenticOps.backup.pptx

# 3. Overwrite upload (file_token keeps the same link)
SIZE=$(stat -c %s "$FEISHU_DOC")   # macOS: stat -f%z "$FEISHU_DOC"
curl -fsS -X POST 'https://open.feishu.cn/open-apis/drive/v1/files/upload_all' \
  -H "Authorization: Bearer $TOKEN" \
  -F "file_name=$(basename "$FEISHU_DOC")" \
  -F 'parent_type=explorer' \
  -F "parent_node=$FEISHU_FOLDER_TOKEN" \
  -F "size=$SIZE" \
  -F "file_token=$FEISHU_FILE_TOKEN" \
  -F "file=@$FEISHU_DOC"
```

Verify the update:

```bash
curl -fsS -H "Authorization: Bearer $TOKEN" \
  "https://open.feishu.cn/open-apis/drive/v1/files/$FEISHU_FILE_TOKEN/download" \
  -o /tmp/AgenticOps.verify.pptx
sha256sum "$FEISHU_DOC" /tmp/AgenticOps.verify.pptx
```

Expect `code: 0` from the upload and identical SHA-256 values. If `file_token` is omitted, a new
file with a new link is created instead of overwriting the existing one.
