#!/usr/bin/env bash
# agentskill-register.sh — register bundled agentskill skills on agenthub offline.
#
# Runs on the intranet host after install.sh. Serves the bundled registry over
# the Docker bridge (no internet) so agenthub can fetch the source payload at
# http://host.docker.internal:8099/registry/skills.json, then runs the
# agentskill pipeline: install -> register -> sync -> pull -> bind-skills.
#
# Usage:
#   sudo ./agentskill-register.sh [--dir <install dir>] [--dry-run] [-h|--help]
#
# Credentials (required for a real run, from the environment):
#   AGENTHUB_EMAIL / AGENTHUB_PASSWORD  owner session (preferred)
#   AGENTHUB_API_KEY                    ahk_... bearer key
#
# Settings read from <install dir>/agenthub.env when present:
#   AGENTHUB_URL AGENTHUB_FILES_DIR AGENTHUB_SKILL_NAMESPACE AGENTHUB_SKILL_AGENT
#   AGENTHUB_CONTAINER AGENT_CONTAINER

set -Eeuo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=0

say() { printf '%s\n' "$*"; }
die() { printf 'agentskill-register.sh: error: %s\n' "$*" >&2; exit 1; }

usage() {
  sed -n '2,18p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
  exit 0
}

while [ $# -gt 0 ]; do
  case "$1" in
    --dir) [ $# -ge 2 ] || die "--dir needs a value"; DIR=$2; shift 2 ;;
    --dir=*) DIR=${1#--dir=}; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage ;;
    *) die "unknown option: $1 (try --help)" ;;
  esac
done

[ -d "$DIR" ] || die "install directory not found: $DIR"
DIR="$(cd "$DIR" && pwd)"
AGENTSKILL_DIR="$DIR/agentskill"
SOURCE_SH="$AGENTSKILL_DIR/scripts/agenthub-skill-source.sh"
[ -f "$SOURCE_SH" ] || die "missing $SOURCE_SH (run install.sh first)"
[ -f "$AGENTSKILL_DIR/registry/skills.json" ] || die "missing $AGENTSKILL_DIR/registry/skills.json"
[ -f "$AGENTSKILL_DIR/registry/agenthub-source.json" ] || die "missing $AGENTSKILL_DIR/registry/agenthub-source.json"

env_get() {
  local file=$1 key=$2 val
  [ -f "$file" ] || return 0
  val=$(awk -F= -v k="$key" '$1==k { sub(/^[^=]*=/, ""); print; exit }' "$file")
  val=${val%$'\r'}
  case "$val" in
    \"*\") val=${val#\"}; val=${val%\"} ;;
    \'*\') val=${val#\'}; val=${val%\'} ;;
  esac
  printf '%s' "$val"
}

HUB_ENV="$DIR/agenthub.env"
HUB_URL="${AGENTHUB_URL:-$(env_get "$HUB_ENV" AGENTHUB_URL)}"
HUB_URL=${HUB_URL:-http://localhost:3500}
FILES_DIR="${AGENTHUB_FILES_DIR:-$(env_get "$HUB_ENV" AGENTHUB_FILES_DIR)}"
FILES_DIR=${FILES_DIR:-/var/lib/agenthub/files}
NAMESPACE="${AGENTHUB_SKILL_NAMESPACE:-$(env_get "$HUB_ENV" AGENTHUB_SKILL_NAMESPACE)}"
NAMESPACE=${NAMESPACE:-agentskill}
TARGET_AGENT="${AGENTHUB_SKILL_AGENT:-$(env_get "$HUB_ENV" AGENTHUB_SKILL_AGENT)}"
TARGET_AGENT=${TARGET_AGENT:-demo-agent}
AGENTHUB_CONTAINER="${AGENTHUB_CONTAINER:-$(env_get "$HUB_ENV" AGENTHUB_CONTAINER)}"
AGENTHUB_CONTAINER=${AGENTHUB_CONTAINER:-agenticops-agenthub-1}
AGENT_CONTAINER="${AGENT_CONTAINER:-$(env_get "$HUB_ENV" AGENT_CONTAINER)}"
AGENT_CONTAINER=${AGENT_CONTAINER:-agenticops-agent-cloud-1}

if [ "$DRY_RUN" -eq 1 ]; then
  say "Dry run; would serve $AGENTSKILL_DIR on the Docker bridge port 8099 and run:"
  for step in "install --apply" "register --apply" "sync --apply" "pull --apply --via host --force" "bind-skills --apply"; do
    say "  $SOURCE_SH $step"
  done
  say "Hub: $HUB_URL; namespace: $NAMESPACE; agent: $TARGET_AGENT; files dir: $FILES_DIR"
  exit 0
fi

if [ -z "${AGENTHUB_EMAIL:-}" ] && [ -z "${AGENTHUB_API_KEY:-}" ]; then
  die "set AGENTHUB_EMAIL/AGENTHUB_PASSWORD (preferred) or AGENTHUB_API_KEY before registering skills"
fi

command -v docker >/dev/null 2>&1 || die "docker is not installed"
command -v python3 >/dev/null 2>&1 || die "python3 is required to serve the local registry"
command -v curl >/dev/null 2>&1 || die "curl is required to wait for the local registry"

BRIDGE_GW=$(docker network inspect bridge --format '{{(index .IPAM.Config 0).Gateway}}' 2>/dev/null || true)
[ -n "$BRIDGE_GW" ] || die "cannot resolve the Docker bridge gateway"

python3 -m http.server 8099 --bind "$BRIDGE_GW" --directory "$AGENTSKILL_DIR" >/dev/null 2>&1 &
SERVER_PID=$!
cleanup() { kill "$SERVER_PID" 2>/dev/null || true; }
trap cleanup EXIT

READY=0
for _ in 1 2 3 4 5 6 7 8 9 10; do
  if curl -fsS --max-time 1 "http://$BRIDGE_GW:8099/registry/skills.json" >/dev/null 2>&1; then
    READY=1
    break
  fi
  sleep 0.2
done
[ "$READY" -eq 1 ] || die "local registry server did not become ready on $BRIDGE_GW:8099"

export AGENTHUB_URL="$HUB_URL"
export AGENTHUB_FILES_DIR="$FILES_DIR"
export AGENTHUB_SKILL_NAMESPACE="$NAMESPACE"
export AGENTHUB_SKILL_AGENT="$TARGET_AGENT"
export AGENTHUB_CONTAINER="$AGENT_CONTAINER"
export AGENT_CONTAINER="$AGENT_CONTAINER"

say "Registering bundled agentskill skills against $HUB_URL"
for step in "install --apply" "register --apply" "sync --apply" "pull --apply --via host --force" "bind-skills --apply"; do
  say "agentskill: $step"
  # shellcheck disable=SC2086
  "$SOURCE_SH" $step
done
say "agentskill skills are registered and bound"
