#!/usr/bin/env bash
# Build the promo film: the cards and the footage of the pages are joined
# into one stream, the background music is laid under it, and the result is
# written as an mp4.
#
# The order comes from out/plan.tsv, which promo.mjs writes:
#
#   card  <file>  0.000  <seconds>     a card of the film
#   clip  -       <start> <end>        the footage of one page
#
# The footage is converted once and then split: the frame rate filter does
# not survive a shared input, so every page is cut from the same converted
# stream instead of from its own copy.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# The caller's environment wins over the resolved defaults, so read the
# overrides before sourcing the file bootstrap wrote.
OUT="${DEMO_OUT:-$SCRIPT_DIR/out}"
FFMPEG_OVERRIDE="${DEMO_FFMPEG:-}"
FONT_DIR_OVERRIDE="${DEMO_FONT_DIR:-}"

# shellcheck source=/dev/null
source "$SCRIPT_DIR/.demo-env"

OUT="${OUT:-$DEMO_OUT}"
FFMPEG="${FFMPEG_OVERRIDE:-${DEMO_FFMPEG:-ffmpeg}}"
FONT_DIR="${FONT_DIR_OVERRIDE:-${DEMO_FONT_DIR:-/usr/share/fonts/truetype/droid}}"

VIDEO="$OUT/video.webm"
PLAN="$OUT/plan.tsv"
MUSIC="$OUT/music.wav"
SUBS="$OUT/agenthub-promo.srt"
TARGET="$OUT/agenthub-promo.mp4"

WIDTH=1440
HEIGHT=900
FPS=25

[ -f "$PLAN" ] || { echo "[compose-promo] missing $PLAN; run promo.mjs first" >&2; exit 1; }
[ -f "$VIDEO" ] || { echo "[compose-promo] missing $VIDEO" >&2; exit 1; }
[ -f "$MUSIC" ] || { echo "[compose-promo] missing $MUSIC" >&2; exit 1; }

# The subtitle filter takes its file name inside a filter argument, where a
# colon separates options from the value.
escape_path() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/:/\\:/g'
}

TOTAL="$(awk -F'\t' '/^#duration/ {print $2}' "$PLAN")"
[ -n "$TOTAL" ] || { echo "[compose-promo] the plan has no duration" >&2; exit 1; }

# First pass: the cards and the pieces of footage, in the order of the plan.
CARDS=()
CLIPS=()
while IFS=$'\t' read -r KIND FILE START END; do
  case "$KIND" in
    card) CARDS+=("$FILE") ;;
    clip) CLIPS+=("$START:$END") ;;
  esac
done <"$PLAN"

[ "${#CARDS[@]}" -gt 0 ] || { echo "[compose-promo] the plan has no cards" >&2; exit 1; }
[ "${#CLIPS[@]}" -gt 0 ] || { echo "[compose-promo] the plan has no footage" >&2; exit 1; }

# The cards come first as the inputs of the film, the footage is the first
# input and the music is the last one.
INPUTS=(-i "$VIDEO")
INDEX=1
for FILE in "${CARDS[@]}"; do
  INPUTS+=(-i "$OUT/$FILE")
  INDEX=$((INDEX + 1))
done
INPUTS+=(-i "$MUSIC")
MUSIC_INDEX=$INDEX

# The recording is converted once: the frame rate of the source is not what
# the film needs, and the frame rate filter cannot be used after a cut.
if [ "${#CLIPS[@]}" -gt 1 ]; then
  SOURCE="[0:v]scale=${WIDTH}:${HEIGHT},setsar=1,fps=${FPS},format=yuv420p,split=${#CLIPS[@]}"
  for ((i = 0; i < ${#CLIPS[@]}; i += 1)); do
    SOURCE="${SOURCE}[src${i}]"
  done
  SOURCE="${SOURCE};"
else
  SOURCE="[0:v]scale=${WIDTH}:${HEIGHT},setsar=1,fps=${FPS},format=yuv420p[src0];"
fi
FILTER="$SOURCE"

# Every page is cut from that stream.
for ((i = 0; i < ${#CLIPS[@]}; i += 1)); do
  RANGE="${CLIPS[$i]}"
  START="${RANGE%%:*}"
  END="${RANGE##*:}"
  # The footage is graded towards the cards: a little more contrast, a
  # little less colour and the faintest vignette, so the console sits in
  # the same warm grey world as the typography without losing the light
  # interface. A strong vignette turns the pale console muddy.
  FILTER="${FILTER}[src${i}]trim=start=${START}:end=${END},setpts=PTS-STARTPTS,eq=contrast=1.03:saturation=0.97,vignette=PI/24[v${i}];"
done

# The cards keep their own order, and the film alternates: a card, the page
# it belongs to, the next card.
CHAIN=""
CARD=0
CLIP=0
while IFS=$'\t' read -r KIND FILE START END; do
  case "$KIND" in
    card)
      FILTER="${FILTER}[$((CARD + 1)):v]scale=${WIDTH}:${HEIGHT},setsar=1,format=yuv420p[c${CARD}];"
      CHAIN="${CHAIN}[c${CARD}]"
      CARD=$((CARD + 1))
      ;;
    clip)
      CHAIN="${CHAIN}[v${CLIP}]"
      CLIP=$((CLIP + 1))
      ;;
  esac
done <"$PLAN"

# The music carries the film, so it sits louder than a narration bed while
# still leaving the console legible. It fades with the picture.
FADE_OUT="$(awk -v total="$TOTAL" 'BEGIN { value = total - 3; if (value < 0) value = 0; printf "%.3f", value }')"
FILTER="${FILTER}[${MUSIC_INDEX}:a]atrim=0:${TOTAL},asetpts=N/SR/TB,loudnorm=I=-18:TP=-1.5:LRA=5,afade=t=in:st=0:d=2,afade=t=out:st=${FADE_OUT}:d=3[aout];"
FILTER="${FILTER}${CHAIN}concat=n=$((CARD + CLIP)):v=1:a=0[cat];"

# The captions are written against the assembled timeline, so they can be
# burned in only after the cards and the footage have been joined.
if [ -f "$SUBS" ]; then
  echo "[compose-promo] burning subtitles from $SUBS" >&2
  FILTER="${FILTER}[cat]subtitles=$(escape_path "$SUBS"):fontsdir=$(escape_path "$FONT_DIR"):force_style='FontName=Droid Sans Fallback,FontSize=13,PrimaryColour=&H00FFFFFF,OutlineColour=&HC0000000,Outline=1.5,Shadow=0.5,MarginV=32,Alignment=2'[vout]"
else
  echo "[compose-promo] no subtitle file, building without captions" >&2
  FILTER="${FILTER}[cat]null[vout]"
fi

echo "[compose-promo] building $TARGET (${TOTAL}s, $CARD cards, $CLIP clips)" >&2
"$FFMPEG" -y -hide_banner -loglevel warning \
  "${INPUTS[@]}" \
  -filter_complex "$FILTER" \
  -map "[vout]" -map "[aout]" \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p \
  -c:a aac -b:a 160k -ar 48000 -ac 2 \
  -movflags +faststart -t "$TOTAL" "$TARGET"

echo "[compose-promo] wrote $TARGET" >&2

ACTUAL="$(awk -F'Duration:' '/Duration:/ {split($2, a, ","); print a[1]}' < <("$FFMPEG" -hide_banner -i "$TARGET" 2>&1) || true)"
echo "[compose-promo] length ${ACTUAL:-unknown}" >&2
