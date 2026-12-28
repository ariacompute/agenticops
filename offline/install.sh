#!/usr/bin/env bash
# install.sh — install AgenticOps from an offline bundle on an air-gapped host.
#
# Run as root from the unpacked bundle directory. The host must already have
# Docker Engine and the Compose v2 plugin; this script verifies them and never
# contacts a registry.
#
# Usage:
#   sudo ./install.sh [options]
#
# Options:
#   --dir <path>          install directory (default: /opt/agenticops)
#   --config-dir <path>   use prepared agent.env/agenthub.env/agentmem.env from <path>
#   --set KEY=VALUE       override a configuration value (repeatable)
#   --non-interactive     never prompt; use defaults and --set values
#   --regenerate-secrets  rotate generated secrets even if values already exist
#   --skip-start          import everything but do not start the stack
#   --skip-verify         do not poll the health endpoints after starting
#   --skip-port-check     do not check whether the published ports are free
#   --force-config        reinstall/overwrite the env files from the bundle
#   --upgrade             upgrade an existing installation (keeps its env files)
#   --dry-run             print the actions without changing anything
#   -h, --help            this text
#
# What it does:
#   1. verifies SHA256SUMS, architecture, Docker/Compose versions, disk and ports
#   2. loads images/images.tar and checks every image ID against manifest.tsv
#   3. copies the compose file, env files, configure.sh, README, dsh plugin bundles
#      and the golden profiles/sdk seed, and installs agentskill skills into both
#      ~/.ariacompute/skills and the agenthub-files volume
#   4. writes .env (AGENTICOPS_PULL_POLICY=never, DOCKER_GID, THINKING_FILTER_HOST /
#      THINKING_FILTER_PORT, public URLs) and generates the agenthub dsh-reclaim token
#      file from AGENT_CLOUD_API_KEY
#   5. seeds the static docker CLI and the agentskill payload into agenticops_agenthub-files
#   6. starts with `docker compose up -d --force-recreate` and polls /healthz

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DIR=/opt/agenticops
CONFIG_DIR=""
NONINTERACTIVE=0
REGENERATE=0
SKIP_START=0
SKIP_VERIFY=0
SKIP_PORT=0
FORCE_CONFIG=0
UPGRADE=0
DRY_RUN=0
SETS=()

say() { printf '%s\n' "$*"; }
warn() { printf 'install.sh: warning: %s\n' "$*" >&2; }
die() { printf 'install.sh: error: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,35p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dir) [ $# -ge 2 ] || die "--dir needs a value"; DIR=$2; shift 2 ;;
    --dir=*) DIR=${1#--dir=}; shift ;;
    --config-dir) [ $# -ge 2 ] || die "--config-dir needs a value"; CONFIG_DIR=$2; shift 2 ;;
    --config-dir=*) CONFIG_DIR=${1#--config-dir=}; shift ;;
    --set) [ $# -ge 2 ] || die "--set needs KEY=VALUE"; SETS+=("$2"); shift 2 ;;
    --set=*) SETS+=("${1#--set=}"); shift ;;
    --non-interactive) NONINTERACTIVE=1; shift ;;
    --regenerate-secrets) REGENERATE=1; shift ;;
    --skip-start) SKIP_START=1; shift ;;
    --skip-verify) SKIP_VERIFY=1; shift ;;
    --skip-port-check) SKIP_PORT=1; shift ;;
    --force-config) FORCE_CONFIG=1; shift ;;
    --upgrade) UPGRADE=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

if [ "$DRY_RUN" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
  die "run as root (e.g. sudo ./install.sh); --dry-run may run unprivileged"
fi

BUNDLE_ROOT="$SCRIPT_DIR"
for req in docker-compose.yml config/agent.env config/agenthub.env config/agentmem.env \
           web/dist/index.html web/nginx.conf.template server-topology/catalog.json \
           images/images.tar images/manifest.tsv bundle-info.txt SHA256SUMS; do
  [ -e "$BUNDLE_ROOT/$req" ] || die "invalid bundle: missing $req"
done

say "Verifying bundle checksums"
( cd "$BUNDLE_ROOT" && sha256sum -c SHA256SUMS >/dev/null ) || die "SHA256SUMS verification failed"

BUNDLE_ARCH=$(awk -F= '$1=="arch"{print $2; exit}' "$BUNDLE_ROOT/bundle-info.txt")
[ -n "$BUNDLE_ARCH" ] || die "bundle-info.txt has no arch"

case "$(uname -m)" in
  x86_64) HOST_ARCH=amd64 ;;
  aarch64|arm64) HOST_ARCH=arm64 ;;
  *) die "unsupported host architecture: $(uname -m)" ;;
esac
[ "$HOST_ARCH" = "$BUNDLE_ARCH" ] || die "bundle is $BUNDLE_ARCH but host is $HOST_ARCH"

command -v docker >/dev/null 2>&1 || die "docker is not installed"
docker info >/dev/null 2>&1 || die "cannot talk to the Docker daemon (is it running? are you in the docker group?)"
docker compose version >/dev/null 2>&1 || die "the Docker Compose v2 plugin is required"
COMPOSE_VERSION=$(docker compose version --short 2>/dev/null || true)
COMPOSE_VERSION=${COMPOSE_VERSION#v}
if [ -n "$COMPOSE_VERSION" ]; then
  MAJOR=${COMPOSE_VERSION%%.*}
  REST=${COMPOSE_VERSION#*.}
  MINOR=${REST%%.*}
  if [ "$MAJOR" -lt 2 ] 2>/dev/null || { [ "$MAJOR" -eq 2 ] && [ "$MINOR" -lt 20 ]; }; then
    die "Docker Compose >= 2.20 is required (found $COMPOSE_VERSION)"
  fi
fi

for cmd in tar sha256sum awk install; do
  command -v "$cmd" >/dev/null 2>&1 || die "required command not found: $cmd"
done

# ---------------------------------------------------------------- preflight ---

existing_parent() {
  local p=$1
  while [ ! -d "$p" ]; do p=$(dirname "$p"); done
  printf '%s' "$p"
}

NEED_BYTES=$(awk -F'\t' 'NR>1 { s += $3 } END { print s + 0 }' "$BUNDLE_ROOT/images/manifest.tsv")
PARENT=$(existing_parent "$DIR")
FREE_KB=$(df -Pk "$PARENT" | awk 'NR==2 { print $4 }')
NEED_KB=$(( (NEED_BYTES + 1023) / 1024 + 2 * 1024 * 1024 ))
if [ "$FREE_KB" -lt "$NEED_KB" ]; then
  die "not enough free space under $PARENT: need ~$(( NEED_KB / 1024 )) MB, have $(( FREE_KB / 1024 )) MB"
fi

EXISTING=0
[ -f "$DIR/docker-compose.yml" ] && EXISTING=1
if [ "$EXISTING" -eq 1 ] && [ "$UPGRADE" -eq 0 ] && [ "$FORCE_CONFIG" -eq 0 ]; then
  die "an installation already exists at $DIR; use --upgrade (or --force-config to reinstall)"
fi
if [ "$UPGRADE" -eq 1 ] && [ "$EXISTING" -eq 0 ]; then
  die "--upgrade requires an existing installation at $DIR"
fi

# The thinking filter's host port is the only interpolated port (see
# docker-compose.yml); resolve it the way Compose does: shell env, then $DIR/.env.
FILTER_PORT=${THINKING_FILTER_PORT:-}
if [ -z "$FILTER_PORT" ] && [ -f "$DIR/.env" ]; then
  FILTER_PORT=$(awk -F= '$1=="THINKING_FILTER_PORT" { v=$2 } END { print v }' "$DIR/.env")
  FILTER_PORT=${FILTER_PORT#\"}; FILTER_PORT=${FILTER_PORT%\"}
fi
FILTER_PORT=${FILTER_PORT:-8787}
case "$FILTER_PORT" in
  *[!0-9]*) die "THINKING_FILTER_PORT must be a port number (got '$FILTER_PORT')" ;;
esac

FILTER_HOST=${THINKING_FILTER_HOST:-}
if [ -z "$FILTER_HOST" ] && [ -f "$DIR/.env" ]; then
  FILTER_HOST=$(awk -F= '$1=="THINKING_FILTER_HOST" { v=$2 } END { print v }' "$DIR/.env")
  FILTER_HOST=${FILTER_HOST#\"}; FILTER_HOST=${FILTER_HOST%\"}
  FILTER_HOST=${FILTER_HOST#\'}; FILTER_HOST=${FILTER_HOST%\'}
fi
FILTER_HOST=${FILTER_HOST:-172.17.0.1}
case "$FILTER_HOST" in
  ""|*[[:space:]]*) die "THINKING_FILTER_HOST must be a host or IP address (got '$FILTER_HOST')" ;;
esac

if [ "$SKIP_PORT" -eq 0 ] && [ "$UPGRADE" -eq 0 ] && command -v ss >/dev/null 2>&1; then
  if docker ps --filter "label=com.docker.compose.project=agenticops" --format '{{.Names}}' 2>/dev/null | grep -q .; then
    warn "agenticops containers are already running; skipping the port check"
  else
    port_busy() {
      ss -ltnH 2>/dev/null | awk -v p=":$1" '$4 ~ p"$" { found = 1 } END { exit !found }'
    }
    # The thinking filter's host port is the only interpolated one (see above).
    # No database port: all three postgres services publish nothing to the host.
    BUSY=""
    for port in 3000 "$FILTER_PORT" 3500 8080; do
      port_busy "$port" && BUSY="$BUSY $port"
    done
    if [ -n "$BUSY" ]; then
      die "host ports already in use:$BUSY (free them or pass --skip-port-check)"
    fi
  fi
fi

CONFIG_SRC="$BUNDLE_ROOT/config"
if [ -n "$CONFIG_DIR" ]; then
  CONFIG_SRC="$(cd "$CONFIG_DIR" && pwd)" || die "cannot enter --config-dir $CONFIG_DIR"
fi
for f in agent.env agenthub.env agentmem.env; do
  [ -f "$CONFIG_SRC/$f" ] || die "missing $f in $CONFIG_SRC"
done

HTTP_CLIENT=""
if command -v curl >/dev/null 2>&1; then HTTP_CLIENT=curl
elif command -v wget >/dev/null 2>&1; then HTTP_CLIENT=wget
fi
if [ "$SKIP_START" -eq 0 ] && [ "$SKIP_VERIFY" -eq 0 ] && [ -z "$HTTP_CLIENT" ]; then
  warn "neither curl nor wget is available; skipping health checks"
  SKIP_VERIFY=1
fi

mutate() {
  if [ "$DRY_RUN" -eq 1 ]; then
    printf 'DRY-RUN:'
    printf ' %q' "$@"
    printf '\n'
  else
    "$@"
  fi
}

# Copy an optional bundle directory to $DIR and make it readable by UID 10001
# in the agent-cloud container (the compose mounts are read-only).
install_bundle_dir() {
  local src=$1 dest=$2
  [ -d "$src" ] || return 0
  mutate install -d -m 0755 "$dest"
  mutate cp -a "$src/." "$dest/"
  if [ "$DRY_RUN" -eq 0 ]; then
    chmod -R a+rX "$dest"
  else
    say "DRY-RUN: chmod -R a+rX $dest"
  fi
}

TARGET_USER="${SUDO_USER:-$(id -un)}"
TARGET_HOME=""
if command -v getent >/dev/null 2>&1; then
  TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6 || true)
fi
[ -n "$TARGET_HOME" ] || TARGET_HOME="${HOME:-/root}"
SKILLS_DIR="$TARGET_HOME/.ariacompute/skills"
if [ "$TARGET_USER" = root ]; then
  warn "SUDO_USER is unset; using $SKILLS_DIR, which the container user may not be able to traverse"
  warn "prefer 'sudo ./install.sh' so the original user's home is used"
fi
DOCKER_GID=$(stat -c '%g' /var/run/docker.sock 2>/dev/null || echo 998)

# ---------------------------------------------------------------- install -----

if [ "$EXISTING" -eq 1 ]; then
  BACKUP="$DIR/backups/$(date +%Y%m%d-%H%M%S)"
  say "Backing up the previous configuration to $BACKUP"
  mutate mkdir -p "$BACKUP"
  for f in docker-compose.yml agent.env agenthub.env agentmem.env .env; do
    if [ -f "$DIR/$f" ]; then
      mutate cp -a "$DIR/$f" "$BACKUP/$f"
    fi
  done
  if [ -f "$DIR/secrets/agent-cloud-admin-key" ]; then
    mutate mkdir -p "$BACKUP/secrets"
    mutate cp -a "$DIR/secrets/agent-cloud-admin-key" "$BACKUP/secrets/agent-cloud-admin-key"
  fi
fi

say "Installing into $DIR"
mutate install -d -m 0755 "$DIR"
mutate install -m 0644 "$BUNDLE_ROOT/docker-compose.yml" "$DIR/docker-compose.yml"

if [ "$DRY_RUN" -eq 0 ] && grep -q '~/.ariacompute/skills' "$DIR/docker-compose.yml"; then
  ESCAPED_SKILLS=$(printf '%s' "$SKILLS_DIR" | sed 's/[&|\\]/\\&/g')
  sed -i "s|~/.ariacompute/skills|$ESCAPED_SKILLS|" "$DIR/docker-compose.yml"
fi

# The compose file bind-mounts both directories read-only into agent-cloud, so
# they must exist even for an empty plugin set.
install_bundle_dir "$BUNDLE_ROOT/dsh-plugins" "$DIR/dsh-plugins"
install_bundle_dir "$BUNDLE_ROOT/dsh-plugin-seed" "$DIR/dsh-plugin-seed"
# Prebuilt Vue demo console and its shared topology catalog (Compose mounts
# both read-only; no image is built on the target host).
install_bundle_dir "$BUNDLE_ROOT/web" "$DIR/web"
install_bundle_dir "$BUNDLE_ROOT/server-topology" "$DIR/server-topology"

if [ "$EXISTING" -eq 0 ] || [ "$FORCE_CONFIG" -eq 1 ]; then
  for f in agent.env agenthub.env agentmem.env; do
    mutate install -m 0600 "$CONFIG_SRC/$f" "$DIR/$f"
  done
else
  say "Keeping the existing env files in $DIR"
fi

mutate install -m 0755 "$BUNDLE_ROOT/configure.sh" "$DIR/configure.sh"
mutate install -m 0644 "$BUNDLE_ROOT/README.md" "$DIR/README.md"
if [ -f "$BUNDLE_ROOT/README_cn.md" ]; then
  mutate install -m 0644 "$BUNDLE_ROOT/README_cn.md" "$DIR/README_cn.md"
fi

say "Preparing $SKILLS_DIR (owned by UID 10001)"
mutate install -d -m 0755 "$SKILLS_DIR"
mutate chown 10001:10001 "$SKILLS_DIR"

if [ -d "$BUNDLE_ROOT/agentskill/skills" ]; then
  say "Installing agentskill skills into $SKILLS_DIR"
  mutate cp -R "$BUNDLE_ROOT/agentskill/skills/." "$SKILLS_DIR/"
  if [ "$DRY_RUN" -eq 0 ]; then
    find "$SKILLS_DIR" -mindepth 1 -type d -exec chmod 0755 {} +
    find "$SKILLS_DIR" -type f -exec chmod 0644 {} +
    chown -R 10001:10001 "$SKILLS_DIR"
  else
    say "DRY-RUN: chmod/chown $SKILLS_DIR for UID 10001"
  fi
  install_bundle_dir "$BUNDLE_ROOT/agentskill" "$DIR/agentskill"
  if [ -f "$BUNDLE_ROOT/agentskill-register.sh" ]; then
    mutate install -m 0755 "$BUNDLE_ROOT/agentskill-register.sh" "$DIR/agentskill-register.sh"
  fi
fi

NEED_CONFIGURE=0
if [ "$EXISTING" -eq 0 ] || [ "$FORCE_CONFIG" -eq 1 ] || [ "$REGENERATE" -eq 1 ] || [ ! -f "$DIR/.env" ] || [ "${#SETS[@]}" -gt 0 ]; then
  NEED_CONFIGURE=1
fi

if [ "$NEED_CONFIGURE" -eq 1 ]; then
  say "Writing site configuration"
  CONFIG_ARGS=(--dir "$DIR")
  [ "$NONINTERACTIVE" -eq 1 ] && CONFIG_ARGS+=(--non-interactive)
  [ "$REGENERATE" -eq 1 ] && CONFIG_ARGS+=(--regenerate-secrets)
  if [ "${#SETS[@]}" -gt 0 ]; then
    for pair in "${SETS[@]}"; do CONFIG_ARGS+=(--set "$pair"); done
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    say "DRY-RUN: $BUNDLE_ROOT/configure.sh ${CONFIG_ARGS[*]}"
  else
    "$BUNDLE_ROOT/configure.sh" "${CONFIG_ARGS[@]}"
  fi
fi

# The offline bundle must never try to pull, including on --upgrade runs where
# configure.sh was skipped.
if [ "$DRY_RUN" -eq 0 ] && [ -f "$DIR/.env" ]; then
  if grep -q '^AGENTICOPS_PULL_POLICY=' "$DIR/.env"; then
    sed -i 's/^AGENTICOPS_PULL_POLICY=.*/AGENTICOPS_PULL_POLICY=never/' "$DIR/.env"
  else
    printf 'AGENTICOPS_PULL_POLICY=never\n' >> "$DIR/.env"
  fi
  if grep -q '^DOCKER_GID=' "$DIR/.env"; then
    sed -i "s/^DOCKER_GID=.*/DOCKER_GID=$DOCKER_GID/" "$DIR/.env"
  else
    printf 'DOCKER_GID=%s\n' "$DOCKER_GID" >> "$DIR/.env"
  fi
  if grep -q '^THINKING_FILTER_PORT=' "$DIR/.env"; then
    sed -i "s/^THINKING_FILTER_PORT=.*/THINKING_FILTER_PORT=$FILTER_PORT/" "$DIR/.env"
  else
    printf 'THINKING_FILTER_PORT=%s\n' "$FILTER_PORT" >> "$DIR/.env"
  fi
  if grep -q '^THINKING_FILTER_HOST=' "$DIR/.env"; then
    sed -i "s/^THINKING_FILTER_HOST=.*/THINKING_FILTER_HOST=$FILTER_HOST/" "$DIR/.env"
  else
    printf 'THINKING_FILTER_HOST=%s\n' "$FILTER_HOST" >> "$DIR/.env"
  fi
  chmod 0600 "$DIR/.env"
fi

# Keep the read-only token file in sync even on --upgrade runs that skipped
# configure.sh, so the compose bind mount always has a readable source.
RECLAIM_TOKEN_FILE="$DIR/secrets/agent-cloud-admin-key"
ensure_reclaim_token() {
  local val tmp
  [ -f "$DIR/agent.env" ] || return 0
  val=$(awk '
    /^[[:space:]]*AGENT_CLOUD_API_KEY=/ {
      sub(/^[^=]*=/, "")
      print
      exit
    }
  ' "$DIR/agent.env")
  val=${val%$'\r'}
  case "$val" in
    \"*\") val=${val#\"}; val=${val%\"} ;;
    \'*\') val=${val#\'}; val=${val%\'} ;;
  esac
  if [ -z "$val" ]; then
    warn "AGENT_CLOUD_API_KEY is empty; cannot write $RECLAIM_TOKEN_FILE"
    return 0
  fi
  if [ "$DRY_RUN" -eq 1 ]; then
    say "DRY-RUN: write $RECLAIM_TOKEN_FILE from AGENT_CLOUD_API_KEY"
    return 0
  fi
  install -d -m 0700 "$DIR/secrets"
  tmp="$RECLAIM_TOKEN_FILE.tmp.$$"
  (umask 022; printf '%s\n' "$val" > "$tmp")
  chmod 0644 "$tmp"
  mv "$tmp" "$RECLAIM_TOKEN_FILE"
}
ensure_reclaim_token

if [ -n "${SUDO_UID:-}" ] && [ -n "${SUDO_GID:-}" ]; then
  for f in agent.env agenthub.env agentmem.env .env docker-compose.yml README.md README_cn.md configure.sh agentskill-register.sh; do
    if [ -f "$DIR/$f" ]; then
      mutate chown "$SUDO_UID:$SUDO_GID" "$DIR/$f"
    fi
  done
  for d in dsh-plugins dsh-plugin-seed agentskill web server-topology; do
    if [ -d "$DIR/$d" ]; then
      mutate chown -R "$SUDO_UID:$SUDO_GID" "$DIR/$d"
    fi
  done
  if [ -d "$DIR/secrets" ]; then
    mutate chown "$SUDO_UID:$SUDO_GID" "$DIR/secrets"
    if [ -f "$RECLAIM_TOKEN_FILE" ]; then
      mutate chown "$SUDO_UID:$SUDO_GID" "$RECLAIM_TOKEN_FILE"
    fi
  fi
fi

# ---------------------------------------------------------------- images ------

say "Loading images (this can take a few minutes)"
if [ "$DRY_RUN" -eq 0 ]; then
  docker load -i "$BUNDLE_ROOT/images/images.tar"
else
  say "DRY-RUN: docker load -i $BUNDLE_ROOT/images/images.tar"
fi

while IFS=$'\t' read -r ref id size; do
  [ "$ref" = ref ] && continue
  [ -n "$ref" ] || continue
  if [ "$DRY_RUN" -eq 0 ]; then
    actual=$(docker image inspect --format '{{.Id}}' "$ref" 2>/dev/null || true)
    [ "$actual" = "$id" ] || die "image $ref is missing or has a different ID after docker load"
  fi
done < "$BUNDLE_ROOT/images/manifest.tsv"

if [ -f "$BUNDLE_ROOT/tools/docker" ]; then
  say "Seeding the sandbox docker CLI into agenticops_agenthub-files"
  mutate docker run --rm --pull never --network none \
    -v agenticops_agenthub-files:/data \
    -v "$BUNDLE_ROOT/tools/docker:/src/docker:ro" \
    debian:bookworm-slim \
    sh -c 'mkdir -p /data/docker-bin && install -m 0755 /src/docker /data/docker-bin/docker && chown 10001:10001 /data/docker-bin /data/docker-bin/docker'
else
  warn "tools/docker is missing; sandbox and computer features stay disabled until it is seeded"
fi

if [ -d "$BUNDLE_ROOT/agentskill/skills" ]; then
  say "Seeding agentskill skills into agenticops_agenthub-files"
  mutate docker run --rm --pull never --network none \
    -v agenticops_agenthub-files:/data \
    -v "$BUNDLE_ROOT/agentskill:/src/agentskill:ro" \
    debian:bookworm-slim \
    sh -c 'mkdir -p /data/agentskill/skills /data/agentskill/registry && cp -R /src/agentskill/skills/. /data/agentskill/skills/ && cp -R /src/agentskill/registry/. /data/agentskill/registry/ && chown -R 10001:10001 /data/agentskill'
fi

# ---------------------------------------------------------------- start -------

COMPOSE=(docker compose --project-directory "$DIR" -f "$DIR/docker-compose.yml")

if [ "$SKIP_START" -eq 1 ]; then
  if [ "$DRY_RUN" -eq 1 ]; then
    say "Dry run complete; nothing was changed."
    exit 0
  fi
  say ""
  say "Installation prepared; the stack was not started."
  say "Start it with:"
  say "  cd $DIR && docker compose up -d --force-recreate"
  exit 0
fi

say "Starting the stack"
mutate "${COMPOSE[@]}" up -d --force-recreate

if [ "$DRY_RUN" -eq 1 ]; then
  say "Dry run complete; nothing was changed."
  exit 0
fi

# ---------------------------------------------------------------- verify ------

http_ok() {
  if [ "$HTTP_CLIENT" = curl ]; then
    curl -fsS -o /dev/null --max-time 3 "$1" 2>/dev/null
  else
    wget -q -O /dev/null -T 3 "$1" 2>/dev/null
  fi
}

if [ "$SKIP_VERIFY" -eq 0 ]; then
  say "Waiting for health endpoints (up to 120s)"
  DEADLINE=$((SECONDS + 120))
  MISSING=""
  while [ "$SECONDS" -lt "$DEADLINE" ]; do
    MISSING=""
    for url in http://127.0.0.1:3000/healthz http://127.0.0.1:3500/healthz http://127.0.0.1:8080/healthz; do
      http_ok "$url" || MISSING="$MISSING $url"
    done
    [ -z "$MISSING" ] && break
    sleep 3
  done
  if [ -n "$MISSING" ]; then
    warn "health check failed for:$MISSING"
    "${COMPOSE[@]}" ps || true
    "${COMPOSE[@]}" logs --tail=50 agent-cloud agenthub agentmem || true
    die "the stack did not become healthy"
  fi
  say "All three health endpoints returned 200"

  INIT_STATUS=$(docker ps -a --filter "name=agenticops-agenthub-files-init" --format '{{.Status}}' 2>/dev/null || true)
  case "$INIT_STATUS" in
    *"Exited (0)"*) say "agenthub-files-init exited 0 as expected" ;;
    "") warn "agenthub-files-init container not found" ;;
    *) warn "agenthub-files-init status: $INIT_STATUS" ;;
  esac

  if "${COMPOSE[@]}" exec -T agenthub docker --version >/dev/null 2>&1; then
    say "Sandbox docker CLI is reachable from agenthub"
  else
    warn "agenthub cannot run the sandbox docker CLI; check the volume seed and DOCKER_GID"
  fi
fi

say ""
say "AgenticOps is installed in $DIR"
say "  agent-cloud  http://127.0.0.1:3000"
say "  agenthub     http://127.0.0.1:3500"
say "  agentmem     http://127.0.0.1:8080"
say ""
say "Review or edit $DIR/.env and the three env files, then recreate:"
say "  cd $DIR && docker compose up -d --force-recreate"
if [ -f "$DIR/dsh-plugin-seed/profiles/sdk/cordis.patch.yml" ]; then
  say "Golden dsh plugin seed: $DIR/dsh-plugin-seed/profiles/sdk (loaded at boot, no pnpm needed)"
fi
if [ -f "$DIR/agentskill-register.sh" ]; then
  say "Register agentskill skills in agenthub with: sudo $DIR/agentskill-register.sh"
fi
say "Re-run configuration later with:"
say "  sudo $DIR/configure.sh --dir $DIR"
say "Offline upgrade: unpack a newer bundle and run:"
say "  sudo ./install.sh --upgrade"
