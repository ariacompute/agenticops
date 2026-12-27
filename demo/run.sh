#!/usr/bin/env bash
# Record the AgentHub console demo end to end:
#
#   bootstrap  -> install and check the dependencies
#   title      -> cut the title card that opens the film
#   narrate    -> synthesise the Chinese voice-over, one file per line
#   record     -> drive the browser like a person and capture the screen
#   assemble   -> lay the voice over the recording, write the subtitles
#   compose    -> burn the subtitles in and mux the audio
#
# With --promo the film is the short one instead: no voice, no subtitles, a
# card between every page and a background music under it.
#
#   bootstrap  -> install and check the dependencies
#   record     -> drive the browser over the short scenario
#   promo      -> cut the cards, render the music, write the plan
#   compose    -> join the cards and the footage, lay the music under it
#
# Credentials come from agenthub.env (parsed, never sourced) or from
# AGENTHUB_EXAMPLE_EMAIL / AGENTHUB_EXAMPLE_PASSWORD.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

BASE_URL="${AGENTHUB_DEMO_BASE_URL:-https://agenthubtest.ariacompute.com}"
OUT=""
VOICE="${AGENTHUB_DEMO_VOICE:-zh-CN-XiaoxiaoNeural}"
SPEED="${AGENTHUB_DEMO_SPEED:--5%}"
PACE="${AGENTHUB_DEMO_PACE:-0.85}"
DRY_RUN=0
PROMO=0
SKIP_TITLE=0
SKIP_NARRATE=0
SKIP_RECORD=0

usage() {
  cat >&2 <<'EOF'
usage: run.sh [options]

  --base-url URL    console to record (default https://agenthubtest.ariacompute.com)
  --out DIR         output directory (default demo/out, demo/out/promo with --promo)
  --voice NAME      edge-tts voice (default zh-CN-XiaoxiaoNeural)
  --speed RATE      speech rate, e.g. -5% (default -5%)
  --pace FACTOR     how long the hand waits in the promo film (default 0.85)
  --promo           make the short film: cards, no voice, background music
  --skip-title      reuse the title card already in the output directory
  --skip-narrate    reuse the voice-over already in the output directory
  --skip-record     reuse the recording already in the output directory
  --dry-run         print the steps without running them
  -h, --help        this text
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --base-url) BASE_URL="$2"; shift 2 ;;
    --out) OUT="$2"; shift 2 ;;
    --voice) VOICE="$2"; shift 2 ;;
    --speed) SPEED="$2"; shift 2 ;;
    --pace) PACE="$2"; shift 2 ;;
    --promo) PROMO=1; shift ;;
    --skip-title) SKIP_TITLE=1; shift ;;
    --skip-narrate) SKIP_NARRATE=1; shift ;;
    --skip-record) SKIP_RECORD=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h | --help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; usage; exit 2 ;;
  esac
done

# The promo film has its own directory, so the long walkthrough and the short
# film never write over each other.
if [ -z "$OUT" ]; then
  if [ "$PROMO" -eq 1 ]; then
    OUT="$SCRIPT_DIR/out/promo"
  else
    OUT="$SCRIPT_DIR/out"
  fi
fi

export DEMO_BASE_URL="$BASE_URL"
export DEMO_OUT="$OUT"
export DEMO_VOICE="$VOICE"
export DEMO_SPEED="$SPEED"

step() { printf '\n=== %s ===\n' "$*"; }

if [ "$DRY_RUN" -eq 1 ]; then
  step "dry run"
  printf 'target   %s\noutput   %s\nvoice    %s\nspeed    %s\n' \
    "$BASE_URL" "$OUT" "$VOICE" "$SPEED"
  if [ "$PROMO" -eq 1 ]; then
    printf 'pace     %s\n' "$PACE"
    printf '\nscenes\n'
    node -e "
      import('${SCRIPT_DIR}/scenario-promo.mjs').then(({ SCENES }) => {
        for (const scene of SCENES) console.log('  ' + scene.label + ' (' + scene.beats.length + ' beats)')
      })
    " 2>/dev/null || true
    printf '\ncards\n'
    node -e "
      const script = require('${SCRIPT_DIR}/promo.json');
      console.log('  ' + script.title.title + '  (' + script.title.seconds + 's)');
      for (const section of script.sections) {
        console.log('  ' + section.title.padEnd(10) + section.eyebrow.padEnd(18) + section.seconds + 's');
      }
      console.log('  ' + script.outro.title + '  (' + script.outro.seconds + 's)');
    " 2>/dev/null || true
    exit 0
  fi
  printf '\nscenes\n'
  node -e "
    import('${SCRIPT_DIR}/scenario.mjs').then(({ SCENES }) => {
      for (const scene of SCENES) console.log('  ' + scene.label + ' (' + scene.beats.length + ' beats)')
    })
  " 2>/dev/null || true
  printf '\nnarration\n'
  node -e "
    const lines = require('${SCRIPT_DIR}/narration.json');
    for (const [key, text] of Object.entries(lines)) console.log('  ' + key.padEnd(28) + text)
  " 2>/dev/null || true
  exit 0
fi

step "bootstrap"
bash "$SCRIPT_DIR/bootstrap.sh"

# shellcheck source=/dev/null
source "$SCRIPT_DIR/.demo-env"
export DEMO_BASE_URL="$BASE_URL"
export DEMO_OUT="$OUT"
export DEMO_VOICE="$VOICE"
export DEMO_SPEED="$SPEED"

mkdir -p "$OUT"

if [ "$PROMO" -eq 1 ]; then
  if [ "$SKIP_RECORD" -eq 0 ]; then
    step "record (promo)"
    node "$SCRIPT_DIR/record.mjs" --scenario scenario-promo.mjs --pace "$PACE"
  else
    step "record (skipped, reusing $OUT/video.webm)"
  fi

  step "cards and music"
  node "$SCRIPT_DIR/promo.mjs"

  step "compose"
  bash "$SCRIPT_DIR/compose-promo.sh"

  step "done"
  ls -lh "$OUT/agenthub-promo.mp4" "$OUT/agenthub-promo.srt" "$OUT/promo.json" "$OUT/plan.tsv" "$OUT/music.wav" >&2
  exit 0
fi

if [ "$SKIP_TITLE" -eq 0 ]; then
  step "title"
  node "$SCRIPT_DIR/title.mjs"
else
  step "title (skipped, reusing $OUT/title.mp4)"
fi

if [ "$SKIP_NARRATE" -eq 0 ]; then
  step "narration"
  "$DEMO_PYTHON" "$SCRIPT_DIR/narrate.py" --out "$OUT" --voice "$VOICE" --speed="$SPEED"
else
  step "narration (skipped, reusing $OUT/audio)"
fi

if [ "$SKIP_RECORD" -eq 0 ]; then
  step "record"
  node "$SCRIPT_DIR/record.mjs"
else
  step "record (skipped, reusing $OUT/video.webm)"
fi

step "assemble"
"$DEMO_PYTHON" "$SCRIPT_DIR/narrate.py" --assemble --out "$OUT"

step "compose"
bash "$SCRIPT_DIR/compose.sh"

step "done"
ls -lh "$OUT/agenthub-demo.mp4" "$OUT/agenthub-demo.srt" "$OUT/narration.md" >&2
if [ -f "$OUT/title.mp4" ]; then
  ls -lh "$OUT/title.mp4" "$OUT/title.json" >&2
fi
