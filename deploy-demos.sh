#!/usr/bin/env bash
# deploy-demos.sh — self-contained host-side helper for AgenticOps: deploy one
# CLI, one MCP server, one skill and one A2A agent demo, seed the agentmem ops
# knowledge bundle, then register those four plus the existing remote agenttest
# agent through the agenthub API.
#
# This script is deliberately independent of the agenthub source checkout: the
# deployment recipes and resource payloads live here. It does not modify any
# compose, env or yml file.
#
# Usage:
#   ./deploy-demos.sh [command] [options]
#
# Commands (default: start):
#   start    deploy the four local demos, publish the skill into the existing
#            agenthub-files volume, and register six resources through the API
#   stop     stop the four local demos; registry records and the skill copy stay
#   restart  stop, then start
#   status   per-demo status plus the six registry records
#   smoke    per-demo smoke plus /probe for the six registry records
#
# Options:
#   --dry-run             print the resolved plan, change nothing
#   --model-id <id>       model id for the gateway agent, default
#                         AGENTHUB_EXAMPLE_MODEL_ID (env or agenthub.env), else
#                         ariacompute/ariamodel
#   --api-base <url>      OpenAI-compatible base url, default
#                         AGENTHUB_EXAMPLE_API_BASE (env or agenthub.env), else
#                         https://gateway.ariacompute.com/v1. Must include the
#                         version path (e.g. .../v1): LiteLLM appends
#                         /chat/completions, so a bare origin 404s
#   --api-key <key>       gateway key, overrides AGENTHUB_EXAMPLE_API_KEY
#                         (env or agenthub.env); prefer the environment
#                         variable — a key on the command line is visible to
#                         other users through ps
#   --agenttest-url <url> override https://agenttest.ariacompute.com (registry only)
#   --agenttest-card-url <url> override the URL /probe fetches for the card
#   -h | --help           this text
#
# Demos (one of each; only the gateway agent needs a credential):
#   CLI    echo            — coreutils binary present in the sandbox image and allowlist
#   MCP    filesystem      — npx supergateway bridge on 0.0.0.0:8002/mcp/filesystem
#   Skill  anthropics-pdf  — git checkout, copied into the agenthub-files volume
#   Agent  google-adk      — gateway variant on 0.0.0.0:8001, card advertises
#                            host.docker.internal so the container can call it
#   agenttest              — registry-only agent at the existing public URL;
#                            no local deployment, no tunnel changes
#
# Configuration: values are parsed (never sourced) from agenthub.env in this
# directory; an exported variable wins over the file and a flag wins over both.
# The gateway key layers the same way (--api-key, then the environment, then
# agenthub.env), but is never written to a file or echoed — it only reaches the
# agent process environment. AGENTHUB_SESSION_TOKEN may skip the API login.
#
# The skill is copied into the existing agenthub-files volume at runtime with
# docker cp; MCP and the local agent are reached by the agenthub container via
# the existing host.docker.internal mapping.
#
# --- end of usage ---

set -euo pipefail

SELF="$0"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HUB_ENV="$SCRIPT_DIR/agenthub.env"
DATA_HOME="${XDG_DATA_HOME:-${HOME:-/tmp}/.local/share}"
DEMO_ROOT="$DATA_HOME/agenticops-demos"

CLI_CMD="echo"
CLI_WORKDIR="$DATA_HOME/agenthub-cli-$CLI_CMD"
CLI_ALLOWLIST_DEFAULT="git,ls,cat,echo,date,aria-memo"
CLI_WAIT=20

MCP_CMD="npx"
MCP_PKG="supergateway@latest"
MCP_HOST="0.0.0.0"
MCP_PORT="8002"
MCP_PATH_DIR="$DEMO_ROOT/mcp-filesystem"
MCP_HTTP_PATH="/mcp/filesystem"
MCP_URL_PATH="/mcp/filesystem"
MCP_WORKDIR="$DATA_HOME/agenthub-mcp-filesystem"
MCP_WAIT=30

SKILL_REPO="https://github.com/anthropics/skills"
SKILL_PACKAGE="skills/pdf"
SKILL_PARENT="$DEMO_ROOT/skills"
SKILL_DIR="$SKILL_PARENT/$SKILL_PACKAGE"
SKILL_WORKDIR="$DATA_HOME/agenthub-skill-anthropics-pdf"
SKILL_WAIT=120

ADVERTISE_HOST="host.docker.internal"
AGENT_HOST="0.0.0.0"
AGENT_PORT="8001"
AGENT_WORKDIR="$DATA_HOME/agenthub-google-adk"
AGENT_VENV="$AGENT_WORKDIR/.venv"
AGENT_MODULE="a2a_agent"
AGENT_APP_NAME="a2a_app"
AGENT_WAIT=60
AGENT_SMOKE_WAIT=120
AGENT_SMOKE_TEXT="ping from deploy-demos.sh"

SKILL_CONTAINER_DIR="/var/lib/agenthub/files/demo-skills/pdf"
SKILL_ENDPOINT="file://$SKILL_CONTAINER_DIR"
AGENTTEST_URL_DEFAULT="https://agenttest.ariacompute.com"
NAMESPACE="agenticops-demo"

COMMAND=""
DRY_RUN=0
AGENTTEST_URL=""
# What the command line asked for. The effective values are resolved once
# agenthub.env has been read, so a flag, an exported variable and the file
# layer in that order.
MODEL_ID_ARG=""
API_BASE_ARG=""
API_KEY_ARG=""
API_KEY_FROM_CLI=0

BODY="$(mktemp)"
COOKIES="$(mktemp)"
CLI_PROBE="$(mktemp)"
trap 'rm -f "$BODY" "$COOKIES" "$CLI_PROBE"' EXIT

print_help() {
  sed -n '2,/^# --- end of usage ---$/p' "$SELF" |
    sed -e 's/^# \{0,1\}//' -e '/^--- end of usage ---$/d'
}

usage_error() {
  echo "$1" >&2
  echo "run '$SELF --help' for the full usage" >&2
  exit 2
}

# Parse KEY=VALUE without sourcing: agenthub.env is data and this script runs
# with set -euo pipefail. Only the keys we need are read; when a key is set
# more than once, the last assignment wins the way a dotenv reader does.
env_value() {
  local key="$1" line value
  line="$(grep "^${key}=" "$HUB_ENV" 2>/dev/null | tail -n 1 || true)"
  [ -n "$line" ] || return 0
  value="${line#*=}"
  value="${value%$'\r'}"
  case "$value" in
    \"*\") value="${value#\"}" && value="${value%\"}" ;;
    \'*\') value="${value#\'}" && value="${value%\'}" ;;
  esac
  printf '%s' "$value"
}

require() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "missing dependency: $1" >&2
    exit 2
  }
}

while [ $# -gt 0 ]; do
  case "$1" in
    -h | --help) print_help; exit 0 ;;
    --dry-run) DRY_RUN=1 ;;
    --model-id) MODEL_ID_ARG="${2:-}"; shift ;;
    --api-base) API_BASE_ARG="${2:-}"; shift ;;
    --api-key) API_KEY_ARG="${2:-}"; shift ;;
    --agenttest-url) AGENTTEST_URL="${2:-}"; shift ;;
    --agenttest-card-url) AGENTTEST_CARD_URL="${2:-}"; shift ;;
    start | stop | restart | status | smoke) COMMAND="$1" ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) usage_error "unexpected argument: $1" ;;
  esac
  shift
done

COMMAND="${COMMAND:-start}"
case "$COMMAND" in
  start | stop | restart | status | smoke) ;;
  *) usage_error "unsupported command: $COMMAND" ;;
esac

# ---- google-adk gateway configuration ---------------------------------------
# Layering, weakest first: built-in default, agenthub.env, an exported
# variable, then the flag. env_value only fills keys present in the file, so
# exporting a variable still wins over the file without tracking its origin.
# The API key has no built-in default: with no flag and no export it falls back
# to agenthub.env, and start still refuses to run if it is empty everywhere.
AGENT_MODEL_ID="${MODEL_ID_ARG:-${AGENTHUB_EXAMPLE_MODEL_ID:-$(env_value AGENTHUB_EXAMPLE_MODEL_ID)}}"
AGENT_MODEL_ID="${AGENT_MODEL_ID:-ariacompute/ariamodel}"
AGENT_API_BASE="${API_BASE_ARG:-${AGENTHUB_EXAMPLE_API_BASE:-$(env_value AGENTHUB_EXAMPLE_API_BASE)}}"
AGENT_API_BASE="${AGENT_API_BASE:-https://gateway.ariacompute.com/v1}"

if [ -n "$API_KEY_ARG" ]; then
  API_KEY="$API_KEY_ARG"
  API_KEY_FROM_CLI=1
else
  API_KEY="${AGENTHUB_EXAMPLE_API_KEY:-$(env_value AGENTHUB_EXAMPLE_API_KEY)}"
  API_KEY_FROM_CLI=0
fi

# These values are interpolated into a generated Python source file, so reject
# anything that could terminate or escape a double-quoted string literal.
for value in "$AGENT_MODEL_ID" "$AGENT_API_BASE"; do
  case "$value" in
    *'"'* | *\\* | *$'\n'*)
      usage_error "model id and api base cannot contain quotes, backslashes or newlines"
      ;;
  esac
done
[ -n "$AGENT_MODEL_ID" ] || usage_error "--model-id cannot be empty"
[ -n "$AGENT_API_BASE" ] || usage_error "--api-base cannot be empty"
# LiteLLM appends /chat/completions to the base url, so a gateway that expects
# a version path needs it here; without it the agent fails with a 404.
case "$AGENT_API_BASE" in
  */v1 | */v1/* | */chat/completions) ;;
  *) echo "note: --api-base has no /v1 path; LiteLLM will call $AGENT_API_BASE/chat/completions (gateways like DashScope return 404)" >&2 ;;
esac

# The agent runs on the host, so it inherits the host shell's HTTP(S)_PROXY.
# Modern google-adk routes its LiteLlm calls through litellm's aiohttp client,
# which honours those variables and tunnels the CONNECT to the gateway. When
# that proxy is a host-loopback forwarder (e.g. WSL2 + Clash at 127.0.0.1:7897)
# it can reset the TLS handshake mid-flight, and the playground surfaces
# "litellm.InternalServerError: ... OpenAIException - Connection error".
# The gateway is normally reachable directly, so exclude its host from the
# proxy for the agent process. This mirrors the stack's NO_PROXY convention:
# in-stack/host-gateway traffic stays direct, everything else keeps the proxy.
# Operators can opt back into proxying the gateway by setting this to 0.
AGENT_GATEWAY_NO_PROXY="${AGENT_GATEWAY_NO_PROXY:-1}"
AGENT_API_HOST="$(python3 - "$AGENT_API_BASE" <<'PY' 2>/dev/null || true
import sys
from urllib.parse import urlparse
print(urlparse(sys.argv[1]).hostname or "")
PY
)"

HTTP_PORT="$(env_value AGENTHUB_HTTP_PORT)"
HTTP_PORT="${HTTP_PORT:-3500}"
BASE_URL="${AGENTHUB_EXAMPLE_BASE_URL:-http://127.0.0.1:$HTTP_PORT}"
BASE_URL="${BASE_URL%/}"
EMAIL="${AGENTHUB_EXAMPLE_EMAIL:-${AGENTHUB_BOOTSTRAP_ADMIN_EMAIL:-$(env_value AGENTHUB_BOOTSTRAP_ADMIN_EMAIL)}}"
EMAIL="${EMAIL:-admin@example.com}"
PASSWORD="${AGENTHUB_EXAMPLE_PASSWORD:-${AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD:-$(env_value AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD)}}"
PASSWORD="${PASSWORD:-change-me-please}"
SESSION_TOKEN="${AGENTHUB_SESSION_TOKEN:-}"
CLI_ALLOWLIST="${AGENTHUB_CLI_ALLOWLIST:-$(env_value AGENTHUB_CLI_ALLOWLIST)}"
CLI_ALLOWLIST="${CLI_ALLOWLIST:-$CLI_ALLOWLIST_DEFAULT}"
AGENTTEST_URL="${AGENTTEST_URL:-${AGENTHUB_DEMO_AGENTTEST_URL:-$AGENTTEST_URL_DEFAULT}}"
AGENTTEST_URL="${AGENTTEST_URL%/}"
# The card URL is what /probe fetches from inside the agenthub container. The
# public tunnel is not reliably reachable from there (WSL2 proxies bind the
# host loopback, and direct Cloudflare egress can time out), so probe the
# in-stack agent-cloud card by default. Reach it by the compose service name on
# the shared agent-api network: host.docker.internal maps to the Docker bridge
# gateway (172.17.0.1), but agent-cloud publishes port 3000 on 127.0.0.1 only,
# so a host-gateway URL is refused and /probe reports resource_unreachable.
# The card itself still advertises the public URL, so A2A calls keep using the
# public endpoint.
AGENTTEST_CARD_URL="${AGENTTEST_CARD_URL:-${AGENTHUB_DEMO_AGENTTEST_CARD_URL:-http://agent-cloud:3000/.well-known/agent-card.json}}"

CLI_STATE="$CLI_WORKDIR/path"
CLI_LOG="$CLI_WORKDIR/$CLI_CMD.log"
MCP_PID_FILE="$MCP_WORKDIR/filesystem.pid"
MCP_PGID_FILE="$MCP_WORKDIR/filesystem.pgid"
MCP_LOG="$MCP_WORKDIR/filesystem.log"
MCP_PORT_FILE="$MCP_WORKDIR/filesystem.port"
MCP_PATH_FILE="$MCP_WORKDIR/filesystem.path"
SKILL_LINK="$SKILL_WORKDIR/current"
SKILL_STATE="$SKILL_WORKDIR/path"
SKILL_LOG="$SKILL_WORKDIR/anthropics-pdf.log"
AGENT_PID_FILE="$AGENT_WORKDIR/google-adk.pid"
AGENT_LOG="$AGENT_WORKDIR/google-adk.log"
AGENT_APP_FILE="$AGENT_WORKDIR/$AGENT_MODULE.py"
AGENT_CARD_URL="http://127.0.0.1:$AGENT_PORT/.well-known/agent-card.json"
MCP_URL="http://127.0.0.1:$MCP_PORT$MCP_URL_PATH"

show_plan() {
  echo "base url:   $BASE_URL"
  echo "workdir:    $DEMO_ROOT"
  echo "cli:        $CLI_CMD (allowlist: $CLI_ALLOWLIST)"
  echo "mcp:        $MCP_HOST:$MCP_PORT$MCP_HTTP_PATH (upstream: npx -y @modelcontextprotocol/server-filesystem $MCP_PATH_DIR)"
  echo "skill:      $SKILL_DIR -> $SKILL_ENDPOINT"
  echo "agent:      $AGENT_HOST:$AGENT_PORT, advertised as $ADVERTISE_HOST (gateway variant)"
  echo "agent model: openai/$AGENT_MODEL_ID via $AGENT_API_BASE"
  echo "agenttest:  $AGENTTEST_URL (registry only, no local deployment)"
  echo "agenttest card probe: $AGENTTEST_CARD_URL (fetched inside agenthub)"
  echo "resources:  $NAMESPACE/* (6 records)"
}

# ---- shared helpers ----------------------------------------------------------

shell_quote() {
  printf "'%s'" "${1//\'/\'\\\'\'}"
}

stdlib_command() {
  local part out=""
  for part in "$@"; do
    out="${out:+$out }$(shell_quote "$part")"
  done
  printf '%s' "$out"
}

allowlisted() {
  local want item
  want="${1,,}"
  local IFS=','
  for item in $CLI_ALLOWLIST; do
    item="$(printf '%s' "$item" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    item="${item,,}"
    if [ "$item" = "$want" ]; then
      return 0
    fi
  done
  return 1
}

port_open() {
  python3 - "${1:-127.0.0.1}" "$2" <<'PY'
import socket, sys

host, port = sys.argv[1], int(sys.argv[2])
if host in ("", "0.0.0.0", "::"):
    host = "127.0.0.1"
try:
    with socket.create_connection((host, port), timeout=0.5):
        sys.exit(0)
except OSError:
    sys.exit(1)
PY
}

pid_alive() {
  [ -s "$1" ] && kill -0 "$(cat "$1")" 2>/dev/null
}

terminate_pid() {
  local pid_file="$1" pid waited=0
  [ -s "$pid_file" ] || return 0
  pid="$(cat "$pid_file")"
  if ! kill -0 "$pid" 2>/dev/null; then
    rm -f "$pid_file"
    return 0
  fi
  kill -TERM "$pid" 2>/dev/null || true
  while [ "$waited" -lt 50 ] && kill -0 "$pid" 2>/dev/null; do
    sleep 0.2
    waited=$((waited + 1))
  done
  if kill -0 "$pid" 2>/dev/null; then
    echo "pid $pid ignored TERM, sending KILL" >&2
    kill -KILL "$pid" 2>/dev/null || true
  fi
  rm -f "$pid_file"
}

# ---- CLI demo ----------------------------------------------------------------

cli_start() {
  local path
  path="$(command -v "$CLI_CMD" 2>/dev/null || true)"
  if [ -z "$path" ]; then
    echo "$CLI_CMD is not on PATH; nothing to deploy" >&2
    echo "install hint: $CLI_CMD is provided by coreutils; nothing to install" >&2
    return 1
  fi
  if ! allowlisted "$CLI_CMD"; then
    echo "$CLI_CMD is on PATH but AGENTHUB_CLI_ALLOWLIST does not contain it" >&2
    echo "server setting: AGENTHUB_CLI_ALLOWLIST=$CLI_ALLOWLIST,$CLI_CMD (restart agenthub after changing it)" >&2
    return 1
  fi
  mkdir -p "$CLI_WORKDIR"
  printf '%s\n' "$path" >"$CLI_STATE"
  printf 'command=%s\npath=%s\nallowlist=%s\nverdict=allowed\n' \
    "$CLI_CMD" "$path" "$CLI_ALLOWLIST" >"$CLI_LOG"
  echo "cli deployed: $CLI_CMD -> $path"
}

cli_stop() {
  rm -f "$CLI_STATE"
  echo "cli unpublished (binary $CLI_CMD is left on PATH)"
}

cli_status() {
  local path verdict
  path="$(command -v "$CLI_CMD" 2>/dev/null || true)"
  verdict="denied"
  allowlisted "$CLI_CMD" && verdict="allowed"
  echo "deployed      $([ -f "$CLI_STATE" ] && echo yes || echo no)"
  echo "command       $CLI_CMD -> ${path:-<not found>}"
  echo "allowlist     $CLI_ALLOWLIST"
  echo "verdict       $verdict"
  [ -f "$CLI_STATE" ] && echo "state         $CLI_STATE ($(cat "$CLI_STATE"))"
  [ -f "$CLI_LOG" ] && { echo "log           $CLI_LOG"; tail -n 5 "$CLI_LOG"; }
  [ -f "$CLI_STATE" ] && [ -n "$path" ]
}

cli_smoke() {
  local probe status
  [ -n "$(command -v "$CLI_CMD" 2>/dev/null || true)" ] || {
    echo "$CLI_CMD is not on PATH; deploy first: $SELF start" >&2
    return 1
  }
  require timeout
  mkdir -p "$CLI_WORKDIR"
  for probe in --version --help version; do
    : >"$CLI_PROBE"
    status=0
    timeout "$CLI_WAIT" "$CLI_CMD" "$probe" >"$CLI_PROBE" 2>&1 || status=$?
    cat "$CLI_PROBE" >>"$CLI_LOG"
    if [ "$status" = "0" ]; then
      echo "cli smoke     $CLI_CMD $probe -> exit 0"
      head -n 10 "$CLI_PROBE"
      return 0
    fi
    echo "  $CLI_CMD $probe exited $status, trying next read-only probe" >&2
  done
  echo "every read-only CLI probe failed; see $CLI_LOG" >&2
  return 1
}

# ---- MCP demo ----------------------------------------------------------------

mcp_pid_alive() {
  pid_alive "$MCP_PID_FILE"
}

mcp_bridge() {
  local stdio
  stdio="$(stdlib_command "$MCP_CMD" -y @modelcontextprotocol/server-filesystem "$MCP_PATH_DIR")"
  printf '%q ' "$MCP_CMD" -y "$MCP_PKG" --stdio "$stdio" \
    --outputTransport streamableHttp --host "$MCP_HOST" --port "$MCP_PORT" \
    --streamableHttpPath "$MCP_HTTP_PATH"
}

mcp_cleanup_failed_start() {
  if [ -s "$MCP_PID_FILE" ]; then
    local pid
    pid="$(cat "$MCP_PID_FILE")"
    if [ -f "$MCP_PGID_FILE" ] && [ "$(cat "$MCP_PGID_FILE" 2>/dev/null || true)" = "$pid" ]; then
      kill -s TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
    else
      kill -TERM "$pid" 2>/dev/null || true
    fi
  fi
  rm -f "$MCP_PID_FILE" "$MCP_PGID_FILE" "$MCP_PORT_FILE" "$MCP_PATH_FILE"
}

mcp_wait_endpoint() {
  local deadline=$(( $(date +%s) + MCP_WAIT ))
  while :; do
    if ! mcp_pid_alive; then
      echo "mcp bridge exited during startup; see $MCP_LOG" >&2
      return 1
    fi
    if grep -q 'npm error code' "$MCP_LOG" 2>/dev/null; then
      echo "mcp bridge reported an npm error; see $MCP_LOG" >&2
      return 1
    fi
    if port_open 127.0.0.1 "$MCP_PORT"; then
      return 0
    fi
    if [ "$(date +%s)" -ge "$deadline" ]; then
      echo "timed out after ${MCP_WAIT}s waiting for $MCP_URL" >&2
      return 1
    fi
    sleep 0.5
  done
}

mcp_start() {
  local stdio pid waited=0
  require python3
  require npx
  command -v setsid >/dev/null 2>&1 || {
    echo "missing dependency: setsid (install with: sudo apt install -y util-linux)" >&2
    return 1
  }
  [ -d "$MCP_PATH_DIR" ] || {
    echo "mcp filesystem root is missing: $MCP_PATH_DIR" >&2
    return 1
  }
  if mcp_pid_alive; then
    if port_open 127.0.0.1 "$MCP_PORT"; then
      echo "mcp filesystem is already running (pid $(cat "$MCP_PID_FILE")) — $MCP_URL"
      return 0
    fi
    echo "mcp has a live pid but $MCP_URL is not listening; run '$SELF restart'" >&2
    return 1
  fi
  if port_open 127.0.0.1 "$MCP_PORT"; then
    echo "port $MCP_PORT is in use and not owned by this script; refusing to touch it" >&2
    echo "find the owner with: ss -ltnp 'sport = :$MCP_PORT'" >&2
    return 1
  fi
  mcp_cleanup_failed_start
  mkdir -p "$MCP_WORKDIR"
  : >"$MCP_LOG"
  stdio="$(stdlib_command "$MCP_CMD" -y @modelcontextprotocol/server-filesystem "$MCP_PATH_DIR")"
  setsid nohup bash -c '
    printf "%s\n" "$$" >"$1"
    shift
    exec "$@"
  ' _ "$MCP_PID_FILE" "$MCP_CMD" -y "$MCP_PKG" --stdio "$stdio" \
    --outputTransport streamableHttp --host "$MCP_HOST" --port "$MCP_PORT" \
    --streamableHttpPath "$MCP_HTTP_PATH" </dev/null >>"$MCP_LOG" 2>&1 &
  while [ ! -s "$MCP_PID_FILE" ] && [ "$waited" -lt 40 ]; do
    sleep 0.1
    waited=$((waited + 1))
  done
  if [ -s "$MCP_PID_FILE" ]; then
    cp "$MCP_PID_FILE" "$MCP_PGID_FILE"
  fi
  if ! mcp_wait_endpoint; then
    tail -n 20 "$MCP_LOG" >&2
    mcp_cleanup_failed_start
    return 1
  fi
  echo "$MCP_PORT" >"$MCP_PORT_FILE"
  echo "$MCP_HTTP_PATH" >"$MCP_PATH_FILE"
  echo "mcp started (pid $(cat "$MCP_PID_FILE")) — endpoint: http://$ADVERTISE_HOST:$MCP_PORT$MCP_HTTP_PATH"
}

mcp_stop() {
  if [ -s "$MCP_PID_FILE" ]; then
    local pid
    pid="$(cat "$MCP_PID_FILE")"
    if [ -f "$MCP_PGID_FILE" ] && [ "$(cat "$MCP_PGID_FILE" 2>/dev/null || true)" = "$pid" ]; then
      kill -s TERM -- "-$pid" 2>/dev/null || kill -TERM "$pid" 2>/dev/null || true
      local waited=0
      while [ "$waited" -lt 50 ] && kill -0 "$pid" 2>/dev/null; do
        sleep 0.2
        waited=$((waited + 1))
      done
      if kill -0 "$pid" 2>/dev/null; then
        kill -s KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid" 2>/dev/null || true
      fi
      echo "stopped mcp bridge (pid $pid)"
    else
      terminate_pid "$MCP_PID_FILE"
      echo "stopped mcp bridge"
    fi
  else
    echo "mcp is not running"
  fi
  rm -f "$MCP_PGID_FILE" "$MCP_PORT_FILE" "$MCP_PATH_FILE"
}

mcp_status() {
  echo "running       $(mcp_pid_alive && echo "pid $(cat "$MCP_PID_FILE")" || echo no)"
  echo "endpoint      http://$ADVERTISE_HOST:$MCP_PORT$MCP_HTTP_PATH"
  echo "bridge        $(mcp_bridge)"
  echo "root          $MCP_PATH_DIR"
  if port_open 127.0.0.1 "$MCP_PORT"; then
    echo "listen        yes"
  else
    echo "listen        no"
  fi
  [ -f "$MCP_LOG" ] && { echo "log           $MCP_LOG"; tail -n 8 "$MCP_LOG"; }
  mcp_pid_alive
}

mcp_smoke() {
  mcp_pid_alive || {
    echo "mcp is not running; deploy first: $SELF start" >&2
    return 1
  }
  port_open 127.0.0.1 "$MCP_PORT" || {
    echo "$MCP_URL is not accepting connections; see $MCP_LOG" >&2
    return 1
  }
  echo "POST          http://$ADVERTISE_HOST:$MCP_PORT$MCP_HTTP_PATH"
  python3 - "$MCP_URL" "$MCP_WAIT" <<'PY'
import json, sys, time
import urllib.error
import urllib.request

url, wait = sys.argv[1], float(sys.argv[2])
deadline = time.time() + wait
payload = {"jsonrpc": "2.0", "id": 1, "method": "tools/list", "params": {}}
last = ""
while time.time() < deadline:
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json", "Accept": "application/json, text/event-stream"},
        method="POST",
    )
    try:
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
        with opener.open(req, timeout=5) as resp:
            if "text/event-stream" in resp.headers.get("Content-Type", ""):
                doc = None
                for raw in resp:
                    line = raw.decode("utf-8", "replace").strip()
                    if not line.startswith("data:"):
                        continue
                    try:
                        doc = json.loads(line[5:].strip())
                    except ValueError:
                        continue
                    if isinstance(doc, dict) and ("result" in doc or "error" in doc):
                        break
            else:
                body = resp.read()
                doc = json.loads(body) if body else None
        if isinstance(doc, dict) and "error" in doc:
            err = doc["error"]
            print("  tools/list error %s: %s" % (err.get("code"), err.get("message")))
            sys.exit(1)
        tools = ((doc or {}).get("result") or {}).get("tools") or []
        if not tools:
            raise RuntimeError("no tools in the tools/list response")
        print("  tools/list    %d tool(s)" % len(tools))
        for tool in tools[:20]:
            print("    - %s" % (tool.get("name") or "?"))
        sys.exit(0)
    except Exception as exc:
        last = str(exc)
        time.sleep(1)
print("timed out after %ss waiting for tools/list" % sys.argv[2])
if last:
    print("  last error: %s" % last[:200])
sys.exit(1)
PY
}

# ---- Skill demo --------------------------------------------------------------

skill_start() {
  require git
  require timeout
  mkdir -p "$SKILL_WORKDIR" "$(dirname "$SKILL_PARENT")"
  if [ -f "$SKILL_DIR/SKILL.md" ]; then
    echo "skill already present: $SKILL_DIR/SKILL.md"
  else
    if [ -e "$SKILL_PARENT" ] && [ -n "$(ls -A "$SKILL_PARENT" 2>/dev/null || true)" ]; then
      echo "$SKILL_PARENT exists and is not empty; refusing to clone into it" >&2
      echo "remove it or choose a free DEMO_ROOT" >&2
      return 1
    fi
    echo "cloning $SKILL_REPO into $SKILL_PARENT"
    if ! timeout "$SKILL_WAIT" git clone --depth 1 "$SKILL_REPO" "$SKILL_PARENT" >>"$SKILL_LOG" 2>&1; then
      echo "git clone failed; see $SKILL_LOG" >&2
      return 1
    fi
    [ -f "$SKILL_DIR/SKILL.md" ] || {
      echo "clone finished but $SKILL_DIR/SKILL.md is missing" >&2
      return 1
    }
  fi
  ln -sfn "$SKILL_DIR" "$SKILL_LINK"
  printf '%s\n' "$SKILL_DIR" >"$SKILL_STATE"
  echo "skill deployed at $SKILL_DIR — manual: $SKILL_DIR/SKILL.md"
}

skill_stop() {
  rm -f "$SKILL_LINK" "$SKILL_STATE"
  echo "skill unpublished (checkout in $SKILL_PARENT is kept)"
}

skill_status() {
  local size="-"
  [ -f "$SKILL_DIR/SKILL.md" ] && size="$(wc -c <"$SKILL_DIR/SKILL.md" | tr -d '[:space:]')"
  echo "deployed      $([ -f "$SKILL_STATE" ] && [ -L "$SKILL_LINK" ] && echo yes || echo no)"
  echo "directory     $SKILL_DIR"
  echo "manual        $SKILL_DIR/SKILL.md (${size} bytes)"
  echo "link          $SKILL_LINK -> $(readlink "$SKILL_LINK" 2>/dev/null || echo '<none>')"
  [ -f "$SKILL_LOG" ] && { echo "log           $SKILL_LOG"; tail -n 5 "$SKILL_LOG"; }
  [ -f "$SKILL_STATE" ] && [ -L "$SKILL_LINK" ] && [ -f "$SKILL_DIR/SKILL.md" ]
}

skill_smoke() {
  [ -f "$SKILL_DIR/SKILL.md" ] || {
    echo "no manual at $SKILL_DIR/SKILL.md; deploy first: $SELF start" >&2
    return 1
  }
  python3 - "$SKILL_DIR/SKILL.md" <<'PY'
import os, sys

path = sys.argv[1]
size = os.path.getsize(path)
if size == 0:
    print("  ! %s is empty" % path)
    sys.exit(1)
with open(path, encoding="utf-8", errors="replace") as fh:
    text = fh.read()
print("  manual       %s (%d bytes, %d lines)" % (path, size, len(text.splitlines())))
front = {}
if text.startswith("---"):
    head = text.split("---", 2)
    if len(head) > 2:
        for line in head[1].splitlines():
            if ":" in line:
                key, value = line.split(":", 1)
                front[key.strip()] = value.strip()
for key in ("name", "description"):
    if front.get(key):
        print("  %-13s %s" % (key, front[key][:160]))
for line in text.splitlines()[:8]:
    print("    " + line[:160])
PY
}

copy_skill_to_container() {
  local cid
  [ -f "$SKILL_DIR/SKILL.md" ] || {
    echo "skill manual missing: $SKILL_DIR/SKILL.md" >&2
    return 1
  }
  require docker
  cid="$(cd "$SCRIPT_DIR" && docker compose ps -q agenthub 2>/dev/null || true)"
  [ -n "$cid" ] || {
    echo "agenthub container is not running; start the compose stack first" >&2
    return 1
  }
  docker exec "$cid" mkdir -p "$SKILL_CONTAINER_DIR" >/dev/null
  docker cp "$SKILL_DIR/." "$cid:$SKILL_CONTAINER_DIR" >/dev/null
  echo "skill copied into $cid:$SKILL_CONTAINER_DIR"
}

# ---- Agent demo --------------------------------------------------------------

agent_pid_alive() {
  pid_alive "$AGENT_PID_FILE"
}

agent_deps_present() {
  "$AGENT_VENV/bin/python" - <<'PY' >/dev/null 2>&1
import importlib
for name in ("google.adk", "uvicorn", "litellm"):
    importlib.import_module(name)
PY
}

agent_ensure_venv() {
  if [ ! -x "$AGENT_VENV/bin/python" ]; then
    echo "creating venv in $AGENT_VENV"
    python3 -m venv "$AGENT_VENV" || return 1
  fi
  if agent_deps_present; then
    echo "agent dependencies already present"
    return 0
  fi
  echo "installing google-adk[a2a] uvicorn litellm — first run takes a while"
  "$AGENT_VENV/bin/python" -m pip install --disable-pip-version-check -q --upgrade pip || return 1
  "$AGENT_VENV/bin/python" -m pip install --disable-pip-version-check -q \
    'google-adk[a2a]' uvicorn litellm || return 1
}

agent_write_app() {
  cat >"$AGENT_APP_FILE" <<PY
"""Generated by deploy-demos.sh — gateway-backed ADK agent over A2A.

Do not edit by hand: rerun the script. The gateway key is read from the
environment only, so it never lands here, in the pid file or in the log.
"""
import os

from google.adk.agents import Agent
from google.adk.models.lite_llm import LiteLlm

try:
    from google.adk.a2a import to_a2a
except ImportError:
    from google.adk.a2a.utils.agent_to_a2a import to_a2a

HOST = "$ADVERTISE_HOST"
PORT = $AGENT_PORT
MODEL_ID = "$AGENT_MODEL_ID"
API_BASE = "$AGENT_API_BASE"
API_KEY_ENV = "AGENTHUB_EXAMPLE_API_KEY"

api_key = os.environ.get(API_KEY_ENV)
if not api_key:
    raise SystemExit(API_KEY_ENV + " is empty: export it before starting the agent")

root_agent = Agent(
    name="aria_adk_llm_agent",
    model=LiteLlm(model="openai/" + MODEL_ID, api_base=API_BASE, api_key=api_key),
    description="ADK agent served over A2A and backed by the Aria gateway.",
    instruction="You are a concise assistant. Answer the user's question directly.",
)

try:
    a2a_app = to_a2a(root_agent, host=HOST, port=PORT)
except TypeError:
    a2a_app = to_a2a(root_agent, port=PORT)
PY
}

card_advertises_host() {
  python3 - "$ADVERTISE_HOST" "$BODY" <<'PY'
import json, sys

try:
    with open(sys.argv[2], encoding="utf-8") as fh:
        card = json.load(fh)
except (ValueError, OSError):
    sys.exit(1)
url = card.get("url") or (card.get("supportedInterfaces") or [{}])[0].get("url") or ""
sys.exit(0 if sys.argv[1] in url else 1)
PY
}

agent_wait_card() {
  local deadline=$(( $(date +%s) + AGENT_WAIT )) code
  while :; do
    code="$(curl -s -o "$BODY" -m 3 -w '%{http_code}' --noproxy '*' "$AGENT_CARD_URL" 2>/dev/null || true)"
    if [ "${code:-000}" = "200" ] && card_advertises_host; then
      return 0
    fi
    if ! agent_pid_alive; then
      echo "agent exited before it served a card; see $AGENT_LOG" >&2
      tail -n 15 "$AGENT_LOG" >&2 || true
      return 1
    fi
    if [ "$(date +%s)" -ge "$deadline" ]; then
      echo "timed out after ${AGENT_WAIT}s waiting for $AGENT_CARD_URL" >&2
      tail -n 15 "$AGENT_LOG" >&2 || true
      return 1
    fi
    sleep 1
  done
}

resolve_agent_api_key() {
  if [ -z "$API_KEY" ]; then
    echo "the gateway key is empty: pass --api-key, export AGENTHUB_EXAMPLE_API_KEY, or set it in $HUB_ENV" >&2
    return 1
  fi
  if [ "$API_KEY_FROM_CLI" = "1" ]; then
    echo "note: --api-key is visible in 'ps'; prefer exporting AGENTHUB_EXAMPLE_API_KEY" >&2
  fi
}

agent_start() {
  require python3
  require curl
  resolve_agent_api_key || return 1
  python3 -c 'import venv' >/dev/null 2>&1 || {
    echo "python3 cannot create a venv; install python3-venv python3-pip" >&2
    return 1
  }
  if agent_pid_alive; then
    echo "agent is already running (pid $(cat "$AGENT_PID_FILE")) — card: $AGENT_CARD_URL"
    return 0
  fi
  if port_open 127.0.0.1 "$AGENT_PORT"; then
    echo "port $AGENT_PORT is in use and not owned by this script; refusing to touch it" >&2
    echo "find the owner with: ss -ltnp 'sport = :$AGENT_PORT'" >&2
    return 1
  fi
  mkdir -p "$AGENT_WORKDIR"
  agent_ensure_venv || return 1
  agent_write_app
  : >"$AGENT_LOG"
  (
    cd "$AGENT_WORKDIR"
    export AGENTHUB_EXAMPLE_API_KEY="$API_KEY"
    # Keep the model gateway off the host proxy path (see AGENT_GATEWAY_NO_PROXY
    # above). Append rather than replace so an operator's NO_PROXY entries stay.
    if [ "$AGENT_GATEWAY_NO_PROXY" = "1" ] && [ -n "$AGENT_API_HOST" ]; then
      export NO_PROXY="${NO_PROXY:+$NO_PROXY,}$AGENT_API_HOST"
      export no_proxy="${no_proxy:+$no_proxy,}$AGENT_API_HOST"
    fi
    nohup "$AGENT_VENV/bin/uvicorn" "$AGENT_MODULE:$AGENT_APP_NAME" \
      --host "$AGENT_HOST" --port "$AGENT_PORT" >>"$AGENT_LOG" 2>&1 &
    echo $! >"$AGENT_PID_FILE"
  )
  agent_wait_card || { rm -f "$AGENT_PID_FILE"; return 1; }
  echo "agent started (pid $(cat "$AGENT_PID_FILE")) — card advertises $ADVERTISE_HOST:$AGENT_PORT"
}

agent_stop() {
  terminate_pid "$AGENT_PID_FILE"
  echo "agent stopped"
}

agent_status() {
  echo "running       $(agent_pid_alive && echo "pid $(cat "$AGENT_PID_FILE")" || echo no)"
  local code
  code="$(curl -s -o "$BODY" -m 5 -w '%{http_code}' --noproxy '*' "$AGENT_CARD_URL" 2>/dev/null || true)"
  echo "card          $AGENT_CARD_URL -> ${code:-000}"
  if [ "${code:-000}" = "200" ]; then
    python3 - "$BODY" <<'PY'
import json, sys

try:
    card = json.load(open(sys.argv[1]))
except ValueError:
    print("  ! card was not JSON")
    sys.exit(0)
interfaces = card.get("supportedInterfaces") or []
if interfaces:
    card.setdefault("url", interfaces[0].get("url"))
for key in ("name", "url", "protocolVersion", "version"):
    value = card.get(key)
    if isinstance(value, str) and value:
        print("  %-16s %s" % (key, value[:120]))
PY
  fi
  [ -f "$AGENT_LOG" ] && echo "log           $AGENT_LOG"
  agent_pid_alive
}

agent_smoke() {
  local code payload
  code="$(curl -s -o "$BODY" -m 5 -w '%{http_code}' --noproxy '*' "$AGENT_CARD_URL" 2>/dev/null || true)"
  [ "${code:-000}" = "200" ] || {
    echo "no Agent Card at $AGENT_CARD_URL (status ${code:-000}); deploy first: $SELF start" >&2
    return 1
  }
  echo "card          $AGENT_CARD_URL -> 200"
  payload="$(SMOKE_TEXT="$AGENT_SMOKE_TEXT" python3 - <<'PY'
import json, os, uuid

print(json.dumps({
    "jsonrpc": "2.0",
    "id": "deploy-demos-smoke-1",
    "method": "message/send",
    "params": {
        "message": {
            "kind": "message",
            "role": "user",
            "messageId": uuid.uuid4().hex,
            "parts": [{"kind": "text", "type": "text", "text": os.environ["SMOKE_TEXT"]}],
        }
    },
}))
PY
)"
  echo "message/send  http://127.0.0.1:$AGENT_PORT/"
  code="$(curl -s -o "$BODY" -m "$AGENT_SMOKE_WAIT" -w '%{http_code}' \
    --noproxy '*' -X POST "http://127.0.0.1:$AGENT_PORT/" \
    -H 'Content-Type: application/json' --data "$payload" 2>/dev/null || true)"
  echo "status        ${code:-000}"
  python3 - "$BODY" <<'PY'
import json, sys

try:
    reply = json.load(open(sys.argv[1]))
except Exception:
    print("  ! reply was not JSON")
    sys.exit(1)
if "error" in reply:
    err = reply["error"]
    print("  ! rpc error %s: %s" % (err.get("code"), err.get("message")))
    sys.exit(1)
result = reply.get("result") or {}
texts = []


def collect(parts):
    for part in parts or []:
        if isinstance(part, dict) and (part.get("kind") or part.get("type")) == "text":
            texts.append(part.get("text") or "")


collect(result.get("parts"))
for artifact in result.get("artifacts") or []:
    collect(artifact.get("parts"))
status = result.get("status") or {}
collect((status.get("message") or {}).get("parts"))
if texts:
    print("  reply        " + " ".join("".join(texts).split()))
else:
    print("  ! no text part came back")
    print(json.dumps(result)[:600])
    sys.exit(1)
PY
}

# ---- agenthub API ------------------------------------------------------------

api() {
  local method="$1" path="$2" data="${3:-}" data_file="${4:-}"
  local -a args=(-s -o "$BODY" -w '%{http_code}' -X "$method" "$BASE_URL$path"
    --noproxy '*' -H 'Content-Type: application/json' -b "$COOKIES" -c "$COOKIES")
  if [ -n "$SESSION_TOKEN" ]; then
    args+=(-H "X-AgentHub-Session: $SESSION_TOKEN")
  fi
  if [ -n "$data_file" ]; then
    args+=(--data-binary "@$data_file")
  elif [ -n "$data" ]; then
    args+=(--data "$data")
  fi
  curl "${args[@]}" 2>/dev/null || true
}

unreachable() {
  case "$1" in
    '' | 000)
      echo "cannot reach $BASE_URL during $2 — start the compose stack first" >&2
      return 1
      ;;
  esac
  return 0
}

login_api() {
  local code login_body
  if [ -n "$SESSION_TOKEN" ]; then
    echo "using AGENTHUB_SESSION_TOKEN"
  else
    login_body="$(EMAIL="$EMAIL" PASSWORD="$PASSWORD" python3 -c \
      'import json,os; print(json.dumps({"email":os.environ["EMAIL"],"password":os.environ["PASSWORD"]}))')"
    code="$(api POST /api/auth/login "$login_body")"
    unreachable "$code" "login" || return 1
    if [ "$code" != "200" ]; then
      echo "login failed (status $code) as $EMAIL against $BASE_URL" >&2
      sed -n '1,5p' "$BODY" >&2
      return 1
    fi
    echo "logged in as $EMAIL"
  fi
  code="$(api GET /api/auth/me)"
  unreachable "$code" "permission preflight" || return 1
  if [ "$code" != "200" ] || ! grep -q 'resources:write' "$BODY"; then
    echo "$EMAIL has no resources:write on $BASE_URL; use the bootstrap admin" >&2
    sed -n '1,5p' "$BODY" >&2
    return 1
  fi
}

entry_id() {
  python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["id"])' "$1"
}

register_one() {
  local file="$1" id code
  id="$(entry_id "$file")"
  code="$(api POST /api/resources "" "$file")"
  unreachable "$code" "registration of $id" || return 1
  if [ "$code" = "201" ]; then
    echo "  created  $id (201)"
    return 0
  fi
  if [ "$code" = "400" ] && grep -q 'resource_already_exists' "$BODY"; then
    code="$(api PUT "/api/resources/$id" "" "$file")"
    unreachable "$code" "update of $id" || return 1
    if [ "$code" = "200" ]; then
      echo "  updated  $id (200)"
      return 0
    fi
  fi
  echo "  FAILED   $id (status $code)" >&2
  sed -n '1,5p' "$BODY" >&2
  return 1
}

# revoke_api_key drops one key by id. A key that is already gone counts as
# done: this runs on the failure path, where the only goal is to leave no live
# credential behind.
revoke_api_key() {
  local id="$1" code
  [ -n "$id" ] || return 0
  code="$(api DELETE "/api/api-keys/$id")"
  case "$code" in
    204 | 404) return 0 ;;
    *)
      echo "warning: could not revoke api key $id (status ${code:-000})" >&2
      return 1
      ;;
  esac
}

# revoke_earlier_agent_keys drops the "agent-mcp" keys earlier runs minted.
# Every run overwrites the key in agent-cloud, so the previous ones stay valid
# while nobody holds them; revoking them once the new key is in place keeps
# repeated `start` runs from accumulating live credentials.
revoke_earlier_agent_keys() {
  local keep="$1" code id ids
  code="$(api GET /api/api-keys)"
  [ "$code" = "200" ] || return 0
  ids="$(KEEP="$keep" python3 -c '
import json, os, sys

try:
    doc = json.load(open(sys.argv[1]))
except (ValueError, OSError):
    sys.exit(0)
for key in doc.get("apiKeys") or []:
    if key.get("name") == "agent-mcp" and not key.get("revoked") and key.get("id") != os.environ["KEEP"]:
        print(key["id"])
' "$BODY" 2>/dev/null || true)"
  for id in $ids; do
    revoke_api_key "$id" || true
  done
}

# provision_hub_api_key mints a scoped agenthub key for the agent-cloud
# container. The raw token is returned exactly once and is written straight to
# the container's credentials volume; it is never echoed or stored on the host.
# A run that cannot finish revokes the key it just minted, so a failed start
# leaves no credential behind and the next run starts from the same state.
provision_hub_api_key() {
  local code token key_id user_id cid
  code="$(api POST /api/api-keys '{"name":"agent-mcp","scopes":["resources:read","tasks:read","tasks:write"]}')"
  if ! unreachable "$code" "agenthub api key creation"; then
    return 1
  fi
  if [ "$code" != "201" ]; then
    echo "api key creation failed (status $code)" >&2
    sed -n '1,5p' "$BODY" >&2
    return 1
  fi
  key_id="$(python3 -c 'import json,sys; print((json.load(open(sys.argv[1])).get("apiKey") or {}).get("id",""))' "$BODY" 2>/dev/null || true)"
  token="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("token",""))' "$BODY" 2>/dev/null || true)"
  if [ -z "$token" ]; then
    echo "api key response contained no token" >&2
    revoke_api_key "$key_id" || true
    return 1
  fi
  # The key's user needs a grant on the restricted MCP record: tools/list and
  # the proxied tools/call both go through canAccess, and an ungranted key sees
  # the resource as 404 even with resources:read. The id carries the namespace
  # prefix the payloads use, otherwise the grant names a record that does not
  # exist and the API answers 404 not_found.
  user_id="$(python3 -c 'import json,sys; print((json.load(open(sys.argv[1])).get("apiKey") or {}).get("userId",""))' "$BODY" 2>/dev/null || true)"
  if [ -z "$user_id" ]; then
    echo "api key response contained no userId" >&2
    revoke_api_key "$key_id" || true
    return 1
  fi
  grant_body="$(RESOURCE_ID="$NAMESPACE-mcp-agentmem" USER_ID="$user_id" python3 -c \
    'import json,os; print(json.dumps({"resourceId":os.environ["RESOURCE_ID"],"principalKind":"user","principalId":os.environ["USER_ID"],"level":"write"}))')"
  code="$(api POST /api/grants "$grant_body")"
  if ! unreachable "$code" "MCP grant for the agent api key"; then
    revoke_api_key "$key_id" || true
    return 1
  fi
  if [ "$code" != "201" ]; then
    echo "MCP grant creation failed (status $code)" >&2
    sed -n '1,5p' "$BODY" >&2
    revoke_api_key "$key_id" || true
    return 1
  fi
  echo "  granted agent api key access to $NAMESPACE-mcp-agentmem"
  cid="$(cd "$SCRIPT_DIR" && docker compose ps -q agent-cloud 2>/dev/null || true)"
  if [ -z "$cid" ]; then
    echo "agent-cloud container is not running; cannot deliver the api key" >&2
    revoke_api_key "$key_id" || true
    return 1
  fi
  if ! printf '%s' "$token" | docker exec -i "$cid" sh -c 'umask 077; mkdir -p /app/.aria/credentials && cat > /app/.aria/credentials/agenthub.key'; then
    echo "could not write the api key into agent-cloud" >&2
    revoke_api_key "$key_id" || true
    return 1
  fi
  revoke_earlier_agent_keys "$key_id" || true
  echo "  provisioned agenthub api key for agent-cloud"
}

# Seed agentmem's OKF+Git bundle with the typed ops ontology and demo concepts,
# then rebuild the graph projection. `graph_schema` is read only from
# `type: ontology-schema` documents in the bundle and `check_answerable` needs
# verified/sources metadata, so neither can be created through MCP write tools.
# Re-running overwrites the same files, so seeding is idempotent.
seed_agentmem() {
  local seed_dir="$SCRIPT_DIR/demo/agentmem-bundle" mem_env="$SCRIPT_DIR/agentmem.env"
  local cid pg_cid token code pg_user pg_db pg_pass
  [ -d "$seed_dir" ] || { echo "agentmem seed bundle not found: $seed_dir" >&2; return 1; }
  cid="$(cd "$SCRIPT_DIR" && docker compose ps -q agentmem 2>/dev/null || true)"
  if [ -z "$cid" ]; then
    echo "agentmem container is not running; cannot seed knowledge bundle" >&2
    return 1
  fi
  if ! tar -C "$seed_dir" -cf - . | docker exec -i "$cid" sh -c \
    'cd /app/data/bundle && tar -xf - && chown -R agentmem:agentmem .'; then
    echo "could not copy the seed bundle into agentmem" >&2
    return 1
  fi
  # Searcher.Schema() caches the ontology on its first read. A container that
  # already ran with an empty bundle keeps that empty cache until restarted.
  docker restart "$cid" >/dev/null
  for _ in $(seq 1 40); do
    if curl -sf --noproxy '*' http://127.0.0.1:8080/healthz >/dev/null 2>&1; then
      break
    fi
    sleep 0.5
  done
  token="$(env_value AGENTMEM_MCP_TOKEN)"
  if [ -z "$token" ]; then
    echo "AGENTMEM_MCP_TOKEN is empty; cannot rebuild the agentmem graph index" >&2
    return 1
  fi
  code="$(curl -s -o "$BODY" -w '%{http_code}' --noproxy '*' -X POST \
    -H "Authorization: Bearer $token" http://127.0.0.1:8080/v1/graph/index 2>/dev/null || true)"
  if [ "${code:-000}" != "200" ]; then
    echo "agentmem graph index rebuild failed (status ${code:-000})" >&2
    sed -n '1,5p' "$BODY" >&2
    return 1
  fi
  # Graph nodes are projected from the canonical bundle, but CheckACL reads
  # concepts_meta. Reconcile hashes/visibility so seeded concepts are readable
  # and not flagged stale without going through an MCP write tool.
  pg_cid="$(cd "$SCRIPT_DIR" && docker compose ps -q agentmem-postgres 2>/dev/null || true)"
  pg_user="$(grep '^POSTGRES_USER=' "$mem_env" 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d '\r' || true)"
  pg_db="$(grep '^POSTGRES_DB=' "$mem_env" 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d '\r' || true)"
  pg_pass="$(grep '^POSTGRES_PASSWORD=' "$mem_env" 2>/dev/null | tail -n 1 | cut -d= -f2- | tr -d '\r' || true)"
  if [ -z "$pg_cid" ] || [ -z "$pg_user" ] || [ -z "$pg_db" ] || [ -z "$pg_pass" ]; then
    echo "agentmem postgres credentials are incomplete; cannot reconcile concepts_meta" >&2
    return 1
  fi
  if ! docker exec -e PGPASSWORD="$pg_pass" "$pg_cid" psql -U "$pg_user" -d "$pg_db" \
    -v ON_ERROR_STOP=1 -q -c \
    "INSERT INTO concepts_meta (concept_id, content_hash, commit_sha, visibility, owner, status)
       SELECT concept_id, content_hash, commit_sha, visibility, owner, status FROM graph_nodes
       ON CONFLICT (concept_id) DO UPDATE SET
         content_hash = EXCLUDED.content_hash,
         visibility = EXCLUDED.visibility,
         owner = EXCLUDED.owner,
         status = EXCLUDED.status" >/dev/null; then
    echo "could not reconcile agentmem concepts_meta with the seeded graph" >&2
    return 1
  fi
  code="$(curl -s -o "$BODY" -w '%{http_code}' --noproxy '*' \
    -H "Authorization: Bearer $token" http://127.0.0.1:8080/v1/graph/schema 2>/dev/null || true)"
  if [ "${code:-000}" != "200" ] || ! python3 - "$BODY" <<'PY'
import json, sys
schema = json.load(open(sys.argv[1]))
assert schema.get("node_types") and schema.get("edge_types"), schema
PY
  then
    echo "agentmem graph ontology is still empty after seeding" >&2
    sed -n '1,5p' "$BODY" >&2
    return 1
  fi
  code="$(curl -s -o "$BODY" -w '%{http_code}' --noproxy '*' \
    -H "Authorization: Bearer $token" http://127.0.0.1:8080/v1/graph 2>/dev/null || true)"
  if [ "${code:-000}" != "200" ] || ! python3 - "$BODY" <<'PY'
import json, sys
stats = json.load(open(sys.argv[1]))
assert stats.get("nodes", 0) >= 100 and stats.get("stale", 0) == 0, stats
PY
  then
    echo "agentmem graph index is incomplete or stale after seeding" >&2
    sed -n '1,5p' "$BODY" >&2
    return 1
  fi
  # Check both the original demo scenario and representative Ubuntu RCA cases.
  for question in \
    '连接池耗尽 接口超时 告警' \
    'Ubuntu 高 load average stress-ng CPU 告警' \
    'OOM killer 内存耗尽 postgresql' \
    'inode 耗尽 磁盘空间尚余' \
    'systemd start-limit-hit 8080 端口占用' \
    '核心交换机 接入交换机 机架 服务器 拓扑'
  do
    code="$(curl -s -o "$BODY" -w '%{http_code}' --noproxy '*' -X POST \
      -H "Authorization: Bearer $token" -H 'Content-Type: application/json' \
      -d "$(python3 -c 'import json,sys; print(json.dumps({"question": sys.argv[1]}, ensure_ascii=False))' "$question")" \
      http://127.0.0.1:8080/v1/graph/answerability 2>/dev/null || true)"
    if [ "${code:-000}" != "200" ] || ! python3 - "$BODY" <<'PY'
import json, sys
cov = json.load(open(sys.argv[1]))
assert cov.get("verdict") == "answerable", cov
PY
    then
      echo "agentmem seeded graph is not answerable for: $question" >&2
      sed -n '1,5p' "$BODY" >&2
      return 1
    fi
  done
  echo "  seeded agentmem knowledge bundle, ontology and graph index"
}

# Resource payloads are embedded here so this script needs no agenthub checkout.
generate_payloads() {
  mkdir -p "$DEMO_ROOT/registry"
  python3 - "$DEMO_ROOT/registry" "$SKILL_ENDPOINT" "$ADVERTISE_HOST" \
    "$MCP_PORT" "$AGENT_PORT" "$AGENTTEST_URL" "$NAMESPACE" "$CLI_ALLOWLIST" \
    "$AGENTTEST_CARD_URL" <<'PY'
import json, os, sys
from urllib.parse import urlparse

out, skill_endpoint, adv, mcp_port, agent_port, agenttest, ns, allowlist, agenttest_card_url = sys.argv[1:10]


def save(doc, filename):
    path = os.path.join(out, filename)
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(doc, fh, indent=2, ensure_ascii=False)
        fh.write("\n")


save({
    "id": ns + "-cli-echo",
    "kind": "cli",
    "namespace": ns,
    "name": "echo",
    "display_name": "echo CLI (AgenticOps)",
    "description": "Coreutils echo, present in the sandbox image; used as a CLI demo that probes healthy.",
    "version": "1.0.0",
    "tags": ["cli"],
    "capabilities": ["run"],
    "metadata": {
        "command": "echo",
        "install": "provided by coreutils; nothing to install",
        "docs": "https://www.gnu.org/software/coreutils/manual/html_node/echo-invocation.html",
    },
    "kind_config": {
        "cli": {
            "command": "echo",
            "allowlist": ["-n", "-e"],
            "timeout_ms": 15000,
            "max_output_bytes": 65536,
        }
    },
}, "01-cli.json")

mcp_url = "http://%s:%s/mcp/filesystem" % (adv, mcp_port)
save({
    "id": ns + "-mcp-filesystem",
    "kind": "mcp",
    "namespace": ns,
    "name": "filesystem-streamable-http",
    "display_name": "MCP Filesystem (local streamable-http bridge)",
    "description": "Stateless stdio-to-Streamable-HTTP bridge for the official filesystem MCP server.",
    "endpoint": mcp_url,
    "transport": "streamable-http",
    "version": "1.0.0",
    "repository": "https://github.com/modelcontextprotocol/servers",
    "tags": ["mcp", "local-bridge"],
    "capabilities": ["tools/list", "tools/call"],
    "metadata": {"docs": "https://github.com/modelcontextprotocol/servers/tree/main/src/filesystem"},
    "kind_config": {
        "mcp": {
            "transport": "streamable-http",
            "url": mcp_url,
            "egress_allowlist": [adv],
            "tool_allowlist": ["read_file", "write_file", "list_directory", "search_files"],
        }
    },
}, "02-mcp.json")

save({
    "id": ns + "-skill-anthropics-pdf",
    "kind": "skill",
    "namespace": ns,
    "name": "pdf",
    "display_name": "Anthropic official pdf skill",
    "description": "The pdf skill from anthropics/skills, served from the agenthub-files volume.",
    "endpoint": skill_endpoint,
    "version": "1.0.0",
    "repository": "https://github.com/anthropics/skills",
    "tags": ["skill"],
    "capabilities": ["extract_text", "fill_form"],
    "metadata": {"docs": "https://github.com/anthropics/skills"},
    "kind_config": {
        "skill": {
            "version": "1.0.0",
            "repository": "https://github.com/anthropics/skills",
            "package": "skills/pdf",
            "triggers": ["pdf", "form filling"],
            "steps": ["read SKILL.md", "extract_text", "fill_form"],
            "tools": ["extract_text", "fill_form"],
            "docs": "SKILL.md",
        }
    },
}, "03-skill.json")

origin = "http://%s:%s" % (adv, agent_port)
card_url = origin + "/.well-known/agent-card.json"
save({
    "id": ns + "-agent-google-adk",
    "kind": "agent",
    "namespace": ns,
    "name": "google-adk",
    "display_name": "Google ADK (gateway, AgenticOps)",
    "description": "Gateway-backed ADK agent served over A2A from this host.",
    "endpoint": origin,
    "version": "1.0.0",
    "repository": "https://github.com/google/adk-python",
    "tags": ["agent"],
    "capabilities": ["run", "run_sse"],
    "metadata": {"port": "8001", "docs": "https://adk.dev/a2a/quickstart-exposing/"},
    "kind_config": {
        "agent": {
            "card_url": card_url,
            "protocol_version": "a2a/1.0",
            "capabilities": ["streaming"],
            "skills": ["run"],
            "egress_allowlist": [adv],
        }
    },
}, "04-agent.json")

knowledge_tools = [
    "search_terms", "get_node", "neighbors", "path", "check_answerable",
    "graph_schema", "graph_stats", "graph_retrieve", "query", "list_concepts",
    "read_knowledge", "list_decisions", "list_computations", "put_knowledge",
    "put_graph_node", "append_graph_edge", "run_computation", "rebuild_graph_index",
]
save({
    "id": ns + "-mcp-agentmem",
    "kind": "mcp",
    "namespace": ns,
    "name": "agentmem-knowledge",
    "display_name": "agentmem Knowledge (read/write, AgenticOps)",
    "description": "agentmem MCP over streamable-http: knowledge and graph retrieval plus writes. The Bearer token is read from AGENTMEM_MCP_TOKEN in the agenthub container; written concepts follow agentmem's ACL (owner = the token's console subject).",
    "endpoint": "http://agentmem:8080/mcp",
    "transport": "streamable-http",
    "version": "1.0.0",
    "tags": ["mcp", "knowledge", "read-write", "graph"],
    "capabilities": ["tools/list", "tools/call", "knowledge:read", "knowledge:write", "graph:write", "compute:run", "migrate:run"],
    "auth_schemes": ["bearer"],
    "metadata": {"docs": "https://github.com/ariacompute/agentmem/blob/main/docs/mcp.md"},
    "kind_config": {
        "mcp": {
            "transport": "streamable-http",
            "url": "http://agentmem:8080/mcp",
            "egress_allowlist": ["agentmem"],
            "auth_schemes": ["bearer"],
            "auth_scheme": "bearer",
            "credential_env": "AGENTMEM_MCP_TOKEN",
            "tool_allowlist": knowledge_tools,
        }
    },
}, "06-mcp-agentmem.json")

host = urlparse(agenttest).hostname or ""
card_host = urlparse(agenttest_card_url).hostname or ""
if not host:
    print("invalid --agenttest-url: %s" % agenttest, file=sys.stderr)
    sys.exit(2)
allowlist = list(dict.fromkeys(h for h in (host, card_host) if h))
save({
    "id": ns + "-agenttest",
    "kind": "agent",
    "namespace": ns,
    "name": "agenttest",
    "display_name": "Agent test (remote A2A)",
    "description": "Already-deployed agent-cloud at agenttest.ariacompute.com; registry-only entry.",
    "endpoint": agenttest,
    "version": "1.0.0",
    "tags": ["agent", "remote"],
    "capabilities": ["run"],
    "metadata": {"docs": "https://github.com/ariacompute/agenthub"},
    "kind_config": {
        "agent": {
            # The card URL is fetched by /probe from inside the agenthub
            # container. Point it at the in-stack agent-cloud by default so the
            # probe does not depend on the public tunnel. The card's advertised
            # URL is whatever A2A_PUBLIC_URL is set to; when that is the
            # in-stack service name (needed for long A2A calls because the
            # public tunnel cuts them at ~120s), allow both hosts here.
            "card_url": agenttest_card_url,
            "protocol_version": "a2a/1.0",
            "capabilities": ["streaming"],
            "skills": ["run"],
            "mcp": [ns + "-mcp-agentmem"],
            "credential_env": "AGENT_REAL_A2A_KEY",
            "timeout_ms": 300000,
            "egress_allowlist": allowlist,
        }
    },
}, "05-agenttest.json")
PY
}

delete_legacy_cli() {
  local code
  code="$(api DELETE "/api/resources/${NAMESPACE}-cli-modelscope")"
  case "$code" in
    204 | 404) ;;
    *) echo "warning: could not remove legacy CLI record (status ${code:-000})" >&2 ;;
  esac
}

# register_one replaces the whole record on PUT, so an agenttest payload with
# skills: ["run"] would wipe the skill resource IDs bound by agentskill's
# bind-skills step. Merge the currently bound IDs before updating.
merge_agenttest_skills() {
  local file="$DEMO_ROOT/registry/05-agenttest.json" code
  code="$(api GET "/api/resources/${NAMESPACE}-agenttest")"
  unreachable "$code" "reading existing agenttest bindings" || return 1
  if [ "$code" != "200" ]; then
    return 0
  fi
  python3 - "$BODY" "$file" <<'PY'
import json, sys
existing, path = sys.argv[1], sys.argv[2]
try:
    current = json.load(open(existing, encoding="utf-8"))
    payload = json.load(open(path, encoding="utf-8"))
except (ValueError, OSError):
    sys.exit(0)
bound = ((current.get("kind_config") or {}).get("agent") or {}).get("skills") or []
cfg = (payload.get("kind_config") or {}).get("agent") or {}
wanted = [s for s in bound if s != "run"] + [s for s in (cfg.get("skills") or []) if s != "run"]
cfg["skills"] = list(dict.fromkeys(wanted))
payload["kind_config"]["agent"] = cfg
json.dump(payload, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=2)
PY
}

register_all() {
  local file failures=0
  generate_payloads
  login_api || return 1
  delete_legacy_cli
  merge_agenttest_skills || return 1
  echo "registering six resources:"
  for file in "$DEMO_ROOT/registry/"*.json; do
    [ -e "$file" ] || continue
    if ! register_one "$file"; then
      failures=$((failures + 1))
    fi
  done
  [ "$failures" -eq 0 ] || { echo "$failures registration(s) failed" >&2; return 1; }
}

probe_all() {
  local file id code health failures=0
  login_api || return 1
  echo "probing resources:"
  for file in "$DEMO_ROOT/registry/"*.json; do
    [ -e "$file" ] || continue
    id="$(entry_id "$file")"
    code="$(api POST "/api/resources/$id/probe")"
    if ! unreachable "$code" "probe of $id"; then
      failures=$((failures + 1))
      continue
    fi
    health="$(python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("health") or (d.get("result") or {}).get("health") or "?")' <"$BODY" 2>/dev/null || true)"
    printf '  %-42s %s health=%s\n' "$id" "$code" "${health:-?}"
    [ "${code:-000}" = "200" ] || failures=$((failures + 1))
  done
  [ "$failures" -eq 0 ]
}

status_resources() {
  local code
  code="$(api GET /api/resources)"
  if ! unreachable "$code" "resource listing" || [ "$code" != "200" ]; then
    echo "registry unavailable (status ${code:-000})" >&2
    return 1
  fi
  python3 - "$NAMESPACE" "$SELF" "$BODY" <<'PY'
import json, sys

ns, script, body = sys.argv[1:4]
try:
    with open(body, encoding="utf-8") as fh:
        doc = json.load(fh)
except (ValueError, OSError):
    print("  ! /api/resources did not return JSON")
    sys.exit(1)
items = doc if isinstance(doc, list) else (doc.get("items") or doc.get("resources") or [])
rows = [e for e in items if isinstance(e, dict) and e.get("namespace") == ns]
rows.sort(key=lambda e: e.get("id") or "")
for e in rows:
    print("  %-42s %-8s %s" % (e.get("id"), e.get("kind"), e.get("endpoint") or "-"))
if not rows:
    print("  no %s/* records yet — run '%s start'" % (ns, script))
PY
}

# ---- orchestration -----------------------------------------------------------

preflight() {
  require python3
  require curl
  require git
  require npx
  require docker
  resolve_agent_api_key || return 1
}

agenttest_card_reachable() {
  local code
  code="$(curl -s -o "$BODY" -m 10 -w '%{http_code}' --noproxy '*' \
    "$AGENTTEST_URL/.well-known/agent-card.json" 2>/dev/null || true)"
  [ "${code:-000}" = "200" ]
}

start_all() {
  local failures=0
  preflight || return 1
  mkdir -p "$MCP_PATH_DIR" "$DEMO_ROOT/registry" "$CLI_WORKDIR" "$SKILL_WORKDIR"

  echo "== CLI: $CLI_CMD =="
  cli_start || failures=$((failures + 1))

  echo "== MCP: filesystem =="
  mcp_start || failures=$((failures + 1))

  echo "== Skill: anthropics-pdf =="
  if skill_start; then
    copy_skill_to_container || failures=$((failures + 1))
  else
    failures=$((failures + 1))
  fi

  echo "== Agent: google-adk gateway =="
  agent_start || failures=$((failures + 1))

  if [ "$failures" -ne 0 ]; then
    echo "$failures local deployment step(s) failed; skipping registration" >&2
    return 1
  fi

  echo "== agenttest card probe =="
  if agenttest_card_reachable; then
    echo "  reachable: $AGENTTEST_URL/.well-known/agent-card.json"
  else
    echo "  warning: $AGENTTEST_URL card is not reachable; A2A calls may fail" >&2
  fi
  echo "  probe card: $AGENTTEST_CARD_URL (fetched inside agenthub)"

  register_all || return 1
  echo "== agentmem: ops knowledge bundle =="
  seed_agentmem || return 1
  provision_hub_api_key || return 1
  probe_all || true
}

stop_all() {
  local failures=0
  agent_stop || failures=$((failures + 1))
  mcp_stop || failures=$((failures + 1))
  skill_stop || failures=$((failures + 1))
  cli_stop || failures=$((failures + 1))
  echo "registry records are kept; agenttest was never deployed"
  [ "$failures" -eq 0 ]
}

status_all_local() {
  echo "== CLI =="; cli_status || true
  echo "== MCP =="; mcp_status || true
  echo "== Skill =="; skill_status || true
  echo "== Agent =="; agent_status || true
}

smoke_all() {
  local failures=0
  cli_smoke || failures=$((failures + 1))
  mcp_smoke || failures=$((failures + 1))
  skill_smoke || failures=$((failures + 1))
  agent_smoke || failures=$((failures + 1))
  probe_all || failures=$((failures + 1))
  [ "$failures" -eq 0 ]
}

if [ "$DRY_RUN" = "1" ]; then
  show_plan
  echo "no agenthub checkout is needed; all recipes and payloads are embedded"
  exit 0
fi

case "$COMMAND" in
  start) start_all ;;
  stop) stop_all ;;
  restart) stop_all && start_all ;;
  status)
    status_all_local
    login_api && status_resources || true
    ;;
  smoke) smoke_all ;;
esac
