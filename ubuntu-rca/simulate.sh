#!/usr/bin/env bash
# simulate.sh — isolated Ubuntu 22.04 fault-injection target for RCA verification.
#
# Runs a dedicated ubuntu:22.04 container on its own Docker bridge (never on
# agenthub-edge), injects real OS/software faults, and guarantees cleanup.
#
# Usage:
#   ./simulate.sh [command] [options]
#
# Commands:
#   start                 build (if needed) and start the isolated target
#   stop                  cleanup faults and remove the target container
#   status                show target and active fault state
#   inject <case-id>      inject one catalog scenario and wait for steady state
#   cleanup [case-id]     revert one or all active injections
#   collect <case-id>     capture real telemetry and ingest into agentmem
#
# Options:
#   --dry-run             print the resolved plan, change nothing
#   --allow-caps          add CAP_SYS_ADMIN/CAP_NET_ADMIN for mount/swap/tc cases
#   --rebuild             rebuild the target image before start
#   --wait <sec>          steady-state wait timeout, default 20
#   -h | --help           this text
#
# Safety: no host sudo, no privileged mode by default, CPUs/memory/pids/filesystem
# capped, and every injection has a cleanup path. Fault scripts only affect the
# target container's own namespaces and dedicated loop filesystems.
#
# --- end of usage ---

set -Eeuo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_NAME="agenticops-ubuntu-rca-target"
NET_NAME="agenticops-ubuntu-rca-net"
IMAGE="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["target_image"])' "$HERE/catalog.json")"
STATE_FILE="$HERE/runs/simulate.state"
DRY_RUN=0
ALLOW_CAPS=0
REBUILD=0
WAIT=20
COMMAND=""
CASE_ID=""
declare -a COLLECT_ARGS=()

usage() { sed -n '2,/^# --- end of usage ---$/p' "${BASH_SOURCE[0]}" | sed -e 's/^# \{0,1\}//' -e '/^--- end of usage ---$/d'; }
die() { printf 'simulate.sh: error: %s\n' "$*" >&2; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY_RUN=1 ;;
    --allow-caps) ALLOW_CAPS=1 ;;
    --rebuild) REBUILD=1 ;;
    --wait) [ $# -ge 2 ] || die "--wait needs a value"; WAIT="$2"; shift ;;
    start|stop|status|cleanup|inject|collect) COMMAND="$1" ;;
    -h|--help) usage; exit 0 ;;
    --no-ingest|--keep-evidence)
      if [ "$COMMAND" = "collect" ]; then COLLECT_ARGS+=("$1"); else die "unknown option: $1 (try --help)"; fi ;;
    --run-id|--purge)
      if [ "$COMMAND" = "collect" ] && [ $# -ge 2 ]; then COLLECT_ARGS+=("$1" "$2"); shift; else die "unknown option: $1 (try --help)"; fi ;;
    -*) die "unknown option: $1 (try --help)" ;;
    *) [ -z "$CASE_ID" ] || die "unexpected argument: $1"; CASE_ID="$1" ;;
  esac
  shift
done
COMMAND="${COMMAND:-status}"

case_ids() {
  python3 -c 'import json,sys; print("\n".join(s["id"] for s in json.load(open(sys.argv[1]))["scenarios"]))' "$HERE/catalog.json"
}

require_case() {
  [ -n "$CASE_ID" ] || die "command '$COMMAND' needs a <case-id>"
  case_ids | grep -qx "$CASE_ID" || die "unknown case-id: $CASE_ID"
  [ -f "$HERE/target/faults/$CASE_ID.sh" ] || die "missing fault script: $CASE_ID.sh"
}

cap_args() {
  if [ "$ALLOW_CAPS" -eq 1 ]; then
    printf '%s' "--cap-add SYS_ADMIN --cap-add NET_ADMIN"
  else
    printf '%s' ""
  fi
}

container_running() {
  [ -n "$(docker ps -q -f "name=^/${TARGET_NAME}$" 2>/dev/null || true)" ]
}

container_exists() {
  [ -n "$(docker ps -aq -f "name=^/${TARGET_NAME}$" 2>/dev/null || true)" ]
}

do_start() {
  command -v docker >/dev/null || die "docker is required"
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "would create network $NET_NAME (if missing)"
    if [ "$REBUILD" -eq 1 ] || ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
      echo "would build $IMAGE from $HERE/target"
    fi
    echo "would run $TARGET_NAME on $NET_NAME (cpus=2, memory=1g, pids-limit=256, caps=$(cap_args))"
    return 0
  fi
  if container_running; then
    echo "$TARGET_NAME is already running"
    return 0
  fi
  if container_exists; then
    docker rm -f "$TARGET_NAME" >/dev/null
  fi
  if ! docker network inspect "$NET_NAME" >/dev/null 2>&1; then
    docker network create --driver bridge "$NET_NAME" >/dev/null
  fi
  if [ "$REBUILD" -eq 1 ] || ! docker image inspect "$IMAGE" >/dev/null 2>&1; then
    echo "building $IMAGE from $HERE/target"
    docker build -t "$IMAGE" "$HERE/target"
  fi
  local -a args=(-d --name "$TARGET_NAME" --network "$NET_NAME"
    --cpus 2 --memory 1g --pids-limit 256 --ulimit nofile=4096:4096)
  # shellcheck disable=SC2206
  local caps; caps="$(cap_args)"
  if [ -n "$caps" ]; then
    # shellcheck disable=SC2206
    args+=($caps)
  fi
  if [ "$(docker info --format '{{.Driver}}' 2>/dev/null || true)" = "overlay2" ]; then
    args+=(--storage-opt size=2g)
  fi
  docker run "${args[@]}" "$IMAGE"
  for _ in $(seq 1 40); do
    if docker exec "$TARGET_NAME" true >/dev/null 2>&1; then
      echo "$TARGET_NAME ready on isolated network $NET_NAME"
      return 0
    fi
    sleep 0.5
  done
  die "target container did not become ready"
}

do_cleanup() {
  local target_case="${1:-}"
  if [ "$DRY_RUN" -eq 1 ]; then
    if [ -n "$target_case" ]; then
      echo "would run cleanup for $target_case"
    else
      echo "would run cleanup for all active injections"
    fi
    return 0
  fi
  if ! container_running; then
    : >"$STATE_FILE"
    return 0
  fi
  local id
  if [ -n "$target_case" ]; then
    docker exec "$TARGET_NAME" bash "/opt/rca/faults/$target_case.sh" cleanup >/dev/null 2>&1 || true
    if [ -f "$STATE_FILE" ]; then
      grep -vx "$target_case" "$STATE_FILE" >"$STATE_FILE.tmp" 2>/dev/null || true
      mv "$STATE_FILE.tmp" "$STATE_FILE"
    fi
  else
    for id in $(case_ids); do
      docker exec "$TARGET_NAME" bash "/opt/rca/faults/$id.sh" cleanup >/dev/null 2>&1 || true
    done
    : >"$STATE_FILE"
  fi
}

do_inject() {
  require_case
  container_running || die "target is not running; run '$0 start' first"
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "would inject $CASE_ID, wait up to ${WAIT}s for steady state, then track in $STATE_FILE"
    return 0
  fi
  do_cleanup "$CASE_ID"
  echo "injecting $CASE_ID"
  docker exec "$TARGET_NAME" bash "/opt/rca/faults/$CASE_ID.sh" inject
  local i=0
  for _ in $(seq 1 "$WAIT"); do
    if docker exec "$TARGET_NAME" bash "/opt/rca/faults/$CASE_ID.sh" steady >/dev/null 2>&1; then
      # Most steady checks only verify the injection process is alive; give
      # /proc loadavg, vmstat and syslog a few seconds to reflect the fault
      # before collect.py takes the fault-window snapshot. Re-check steady
      # afterwards so transient injections cannot expire during the settle wait.
      sleep 10
      if ! docker exec "$TARGET_NAME" bash "/opt/rca/faults/$CASE_ID.sh" steady >/dev/null 2>&1; then
        i=$((i + 1))
        sleep 1
        continue
      fi
      grep -qx "$CASE_ID" "$STATE_FILE" 2>/dev/null || echo "$CASE_ID" >>"$STATE_FILE"
      echo "  steady state reached ($CASE_ID)"
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done
  echo "  steady state not detected within ${WAIT}s; reverting $CASE_ID" >&2
  do_cleanup "$CASE_ID"
  return 1
}

do_status() {
  echo "target: $TARGET_NAME (image $IMAGE, network $NET_NAME, caps=$(cap_args))"
  if container_running; then
    docker ps --filter "name=^/${TARGET_NAME}$" --format '  {{.Names}} {{.Status}} {{.Ports}}'
  else
    echo "  not running"
  fi
  echo "active injections:"
  if [ -s "$STATE_FILE" ]; then
    sed 's/^/  - /' "$STATE_FILE"
  else
    echo "  none"
  fi
}

do_stop() {
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "would cleanup all faults and remove $TARGET_NAME"
    return 0
  fi
  do_cleanup
  if container_exists; then
    docker rm -f "$TARGET_NAME" >/dev/null || true
  fi
  echo "target stopped; isolated network $NET_NAME kept for reuse"
}

mkdir -p "$HERE/runs"
# Ensure state file exists without truncating an existing active list.
[ -f "$STATE_FILE" ] || : >"$STATE_FILE"

case "$COMMAND" in
  start) do_start ;;
  stop) do_stop ;;
  status) do_status ;;
  inject) do_inject ;;
  cleanup) do_cleanup "${CASE_ID:-}" ;;
  collect)
    require_case
    exec python3 "$HERE/collect.py" --case "$CASE_ID" "${COLLECT_ARGS[@]}"
    ;;
esac
