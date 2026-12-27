#!/usr/bin/env bash
# Prepare the host for the AgentHub demo recording: resolve credentials from
# agenthub.env, make sure Playwright, edge-tts and ffmpeg are usable, and
# write the resolved paths to .demo-env for the other scripts to read.
#
# The host has no sudo, so everything here installs into user space.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
HUB_ENV="$REPO_DIR/agenthub.env"
DEMO_ENV="$SCRIPT_DIR/.demo-env"

log() { printf '[bootstrap] %s\n' "$*" >&2; }
die() { printf '[bootstrap] error: %s\n' "$*" >&2; exit 1; }

# Parse KEY=VALUE without sourcing: agenthub.env is data and this script runs
# with set -euo pipefail. Only the keys we need are read.
env_value() {
  local key="$1" line value
  line="$(grep -m1 "^${key}=" "$HUB_ENV" 2>/dev/null || true)"
  [ -n "$line" ] || return 0
  value="${line#*=}"
  value="${value%$'\r'}"
  case "$value" in
    \"*\") value="${value#\"}" && value="${value%\"}" ;;
    \'*\') value="${value#\'}" && value="${value%\'}" ;;
  esac
  printf '%s' "$value"
}

command -v node >/dev/null 2>&1 || die "missing dependency: node"
command -v npm >/dev/null 2>&1 || die "missing dependency: npm"

# --- credentials ------------------------------------------------------------
EMAIL="${AGENTHUB_EXAMPLE_EMAIL:-${AGENTHUB_BOOTSTRAP_ADMIN_EMAIL:-$(env_value AGENTHUB_BOOTSTRAP_ADMIN_EMAIL)}}"
EMAIL="${EMAIL:-admin@example.com}"
PASSWORD="${AGENTHUB_EXAMPLE_PASSWORD:-${AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD:-$(env_value AGENTHUB_BOOTSTRAP_ADMIN_PASSWORD)}}"
PASSWORD="${PASSWORD:-change-me-please}"

# --- Playwright -------------------------------------------------------------
# Reuse the checkout under ../../agenthub/e2e when it is present: it pins a
# Playwright version whose Chromium build is already in ~/.cache/ms-playwright.
# A fresh install otherwise needs a browser download, which is slow.
PLAYWRIGHT_DIR=""
for candidate in \
  "$(cd "$SCRIPT_DIR/../../.." 2>/dev/null && pwd)/agenthub/e2e/node_modules/playwright" \
  "$(cd "$SCRIPT_DIR/../../.." 2>/dev/null && pwd)/agenthub/screenshots/node_modules/playwright" \
  "$SCRIPT_DIR/node_modules/playwright"; do
  if [ -f "$candidate/package.json" ]; then
    PLAYWRIGHT_DIR="$(cd "$candidate" && pwd)"
    break
  fi
done

if [ -z "$PLAYWRIGHT_DIR" ]; then
  log "playwright not found locally, installing into demo/node_modules"
  (cd "$SCRIPT_DIR" && npm install --no-audit --no-fund --silent playwright@1.64.1)
  PLAYWRIGHT_DIR="$SCRIPT_DIR/node_modules/playwright"
fi
PW_VERSION="$(node -e "console.log(require('$PLAYWRIGHT_DIR/package.json').version)")"
log "playwright $PW_VERSION at $PLAYWRIGHT_DIR"

# The Chromium build the pinned Playwright wants must exist locally, otherwise
# the first launch tries to download it.
PW_CHROMIUM_REV="$(node -e "
const b = require('$(cd "$PLAYWRIGHT_DIR" && pwd)/../playwright-core/browsers.json');
const c = b.browsers.find((x) => x.name === 'chromium');
console.log(c ? c.revision : '');
" 2>/dev/null || true)"
if [ -n "$PW_CHROMIUM_REV" ]; then
  if [ -d "$HOME/.cache/ms-playwright/chromium-$PW_CHROMIUM_REV" ] ||
     [ -d "$HOME/.cache/ms-playwright/chromium_headless_shell-$PW_CHROMIUM_REV" ]; then
    log "chromium build $PW_CHROMIUM_REV is present"
  else
    log "chromium build $PW_CHROMIUM_REV missing, downloading"
    (cd "$PLAYWRIGHT_DIR" && npx playwright install chromium)
  fi
fi

# --- python + edge-tts -----------------------------------------------------
PYTHON=""
for candidate in python3.13 python3.12 python3.11 python3; do
  if command -v "$candidate" >/dev/null 2>&1 &&
     "$candidate" -c 'import edge_tts' >/dev/null 2>&1; then
    PYTHON="$(command -v "$candidate")"
    break
  fi
done

if [ -z "$PYTHON" ]; then
  for candidate in python3.13 python3.12 python3.11 python3; do
    command -v "$candidate" >/dev/null 2>&1 || continue
    log "installing edge-tts for $candidate"
    "$candidate" -m pip install --quiet --user edge-tts >/dev/null 2>&1 || true
    if "$candidate" -c 'import edge_tts' >/dev/null 2>&1; then
      PYTHON="$(command -v "$candidate")"
      break
    fi
  done
fi
[ -n "$PYTHON" ] || die "edge-tts is not importable; install it with: pip3 install edge-tts"
log "python $PYTHON with edge-tts"

# --- ffmpeg -----------------------------------------------------------------
FFMPEG=""
if command -v ffmpeg >/dev/null 2>&1; then
  FFMPEG="$(command -v ffmpeg)"
elif [ -x "$SCRIPT_DIR/node_modules/@ffmpeg-installer/linux-x64/ffmpeg" ]; then
  FFMPEG="$SCRIPT_DIR/node_modules/@ffmpeg-installer/linux-x64/ffmpeg"
else
  log "installing ffmpeg via @ffmpeg-installer"
  (cd "$SCRIPT_DIR" && npm install --no-audit --no-fund --silent @ffmpeg-installer/ffmpeg)
  FFMPEG="$SCRIPT_DIR/node_modules/@ffmpeg-installer/linux-x64/ffmpeg"
fi
[ -x "$FFMPEG" ] || die "ffmpeg is still unavailable after the install attempt"

# The compose step needs h264 for the video, aac for the audio and libass for
# the burned-in subtitles. A build without libass silently drops the subtitles.
FF_ENCODERS="$("$FFMPEG" -hide_banner -encoders 2>/dev/null || true)"
FF_FILTERS="$("$FFMPEG" -hide_banner -filters 2>/dev/null || true)"
case "$FF_ENCODERS" in *libx264*) ;; *) die "ffmpeg has no libx264 encoder" ;; esac
case "$FF_ENCODERS" in *aac*) ;; *) die "ffmpeg has no aac encoder" ;; esac
case "$FF_FILTERS" in *subtitles*) ;; *) die "ffmpeg has no subtitles filter (libass)" ;; esac
log "ffmpeg at $FFMPEG (libx264 + aac + libass)"

# --- CJK font ---------------------------------------------------------------
# The subtitles are burned in with libass, which needs a font that actually
# carries the Chinese glyphs. Droid Sans Fallback ships with the image.
FONT_DIR=""
for candidate in \
  /usr/share/fonts/truetype/droid \
  /usr/share/fonts/truetype/wqy \
  /usr/share/fonts/opentype/noto; do
  if [ -d "$candidate" ] && ls "$candidate"/*DroidSansFallback* >/dev/null 2>&1; then
    FONT_DIR="$candidate"
    break
  fi
done
if [ -z "$FONT_DIR" ]; then
  FONT_DIR="$(dirname "$(fc-match -f '%{file}' 'sans-serif:lang=zh-cn' 2>/dev/null || echo '')")"
  [ -d "$FONT_DIR" ] || die "no CJK font found; install fonts-droid-fallback or fonts-wqy-zenhei"
fi
log "CJK font dir $FONT_DIR"

# --- write the resolved environment ----------------------------------------
cat >"$DEMO_ENV" <<EOF
# Generated by demo/bootstrap.sh. Do not edit; re-run bootstrap instead.
DEMO_DIR="$SCRIPT_DIR"
DEMO_REPO_DIR="$REPO_DIR"
DEMO_BASE_URL="${AGENTHUB_DEMO_BASE_URL:-https://agenthubtest.ariacompute.com}"
DEMO_EMAIL="$EMAIL"
DEMO_PASSWORD="$PASSWORD"
DEMO_VOICE="${AGENTHUB_DEMO_VOICE:-zh-CN-XiaoxiaoNeural}"
DEMO_SPEED="${AGENTHUB_DEMO_SPEED:--5%}"
DEMO_OUT="${AGENTHUB_DEMO_OUT:-$SCRIPT_DIR/out}"
DEMO_PLAYWRIGHT_DIR="$PLAYWRIGHT_DIR"
DEMO_PYTHON="$PYTHON"
DEMO_FFMPEG="$FFMPEG"
DEMO_FONT_DIR="$FONT_DIR"
EOF
log "wrote $DEMO_ENV"
