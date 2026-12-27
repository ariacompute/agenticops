#!/usr/bin/env bash
# run.sh — entrypoint for Ubuntu RCA case execution via agenthub API.
#
# Usage:
#   ./run.sh [--static|--live] [--case <id>|--category <cat>|--all]
#            [--dry-run] [--stream] [--report <path>] [--timeout <sec>]
#            [--keep-evidence] [--hub-url <url>]
#
# Default mode is --live: inject the fault into the isolated Ubuntu target,
# collect real telemetry into agentmem, then call agenthub POST /a2a
# (resourceId=agenttest) and assert the four-element RCA contract.
# Use --static to run the generated catalog cases against the seeded bundle
# without touching the target. Credentials are resolved from the environment
# or agenthub.env; nothing is echoed or written to case files.
#
# --- end of usage ---

set -Eeuo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$HERE/.." && pwd)"
HUB_ENV="$ROOT/agenthub.env"

if [ -z "${AGENTHUB_URL:-}" ] && [ -f "$HUB_ENV" ]; then
  AGENTHUB_URL="$(awk -F= '$1=="AGENTHUB_URL" {sub(/^[^=]*=/,""); print; exit}' "$HUB_ENV" | tr -d '\r' | sed -e 's/^"//' -e 's/"$//' -e "s/^'//" -e "s/'\$//")"
fi
export AGENTHUB_URL="${AGENTHUB_URL:-http://localhost:3500}"

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  sed -n '2,/^# --- end of usage ---$/p' "${BASH_SOURCE[0]}" | sed -e 's/^# \{0,1\}//' -e '/^--- end of usage ---$/d'
  exit 0
fi

exec python3 "$HERE/runner.py" "$@"
