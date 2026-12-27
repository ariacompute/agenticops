#!/usr/bin/env bash
# Turn the raw recording and the narration into the final video: the title
# card goes in front, the Chinese subtitles are burned into the picture and
# the voice-over is muxed in.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# The caller's environment wins over the resolved defaults, so read the
# overrides before sourcing the file bootstrap wrote.
OUT="${DEMO_OUT:-$SCRIPT_DIR/out}"
FONT_DIR_OVERRIDE="${DEMO_FONT_DIR:-}"
FFMPEG_OVERRIDE="${DEMO_FFMPEG:-}"

# shellcheck source=/dev/null
source "$SCRIPT_DIR/.demo-env"

OUT="${OUT:-$DEMO_OUT}"
FONT_DIR="${FONT_DIR_OVERRIDE:-${DEMO_FONT_DIR:-/usr/share/fonts/truetype/droid}}"
FFMPEG="${FFMPEG_OVERRIDE:-${DEMO_FFMPEG:-ffmpeg}}"
VIDEO="$OUT/video.webm"
TITLE="$OUT/title.mp4"
AUDIO="$OUT/narration.wav"
SUBTITLES="$OUT/agenthub-demo.srt"
TARGET="$OUT/agenthub-demo.mp4"

WIDTH=1440
HEIGHT=900
FPS=25

[ -f "$VIDEO" ] || { echo "[compose] missing $VIDEO" >&2; exit 1; }

# The subtitles filter reads its path as a filter argument, where a colon
# separates the options from the file name.
escape_path() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/:/\\:/g'
}

# ffprobe is not shipped with the static ffmpeg build, but ffmpeg itself
# prints the duration on stderr.
duration_of() {
  "$FFMPEG" -hide_banner -i "$1" 2>&1 | "${DEMO_PYTHON:-python3}" -c '
import re, sys
match = re.search(r"Duration: (\d+):(\d+):(\d+(?:\.\d+)?)", sys.stdin.read())
print(int(match.group(1)) * 3600 + int(match.group(2)) * 60 + float(match.group(3)) if match else 0.0)
' || true
}

SUBTITLE_FILTER=""
if [ -f "$SUBTITLES" ]; then
  # The filter value carries spaces inside force_style, so it has to travel
  # as one argument rather than as a word list.
  SUBTITLE_FILTER="subtitles=$(escape_path "$SUBTITLES"):fontsdir=$(escape_path "$FONT_DIR"):force_style='FontName=Droid Sans Fallback,FontSize=14,PrimaryColour=&H00FFFFFF,OutlineColour=&HC0000000,Outline=1.6,Shadow=0.6,MarginV=34,Alignment=2'"
else
  echo "[compose] no subtitle file, producing a video without subtitles" >&2
fi

# Hold the last frame if the narration outlasts the recording. Without this
# pad -shortest would cut the final words and the closing subtitle.
VIDEO_DURATION="$(duration_of "$VIDEO")"
TITLE_DURATION=0
if [ -f "$TITLE" ]; then
  TITLE_DURATION="$(duration_of "$TITLE")"
fi
AUDIO_DURATION=0
if [ -f "$AUDIO" ]; then
  AUDIO_DURATION="$(duration_of "$AUDIO")"
fi
PAD_SECONDS="$("${DEMO_PYTHON:-python3}" -c 'import sys; print(f"{max(0.0, float(sys.argv[1]) - float(sys.argv[2]) - float(sys.argv[3]) + 0.5):.3f}")' "$AUDIO_DURATION" "$TITLE_DURATION" "$VIDEO_DURATION")"
TPAD=""
if [ "$PAD_SECONDS" != "0.000" ]; then
  TPAD=",tpad=stop_mode=clone:stop_duration=${PAD_SECONDS}"
fi

# The title card is part of the film, not a decoration in front of it: the
# voice-over and the subtitles were already moved by its length, so the card
# and the recording have to become one stream before anything else happens.
INPUT_ARGS=()
if [ -f "$TITLE" ]; then
  echo "[compose] prepending the title card $TITLE" >&2
  INPUT_ARGS=(-i "$TITLE" -i "$VIDEO")
  AUDIO_INDEX=2
  FILTER="[0:v]scale=${WIDTH}:${HEIGHT},setsar=1,fps=${FPS},format=yuv420p,settb=AVTB[card];[1:v]scale=${WIDTH}:${HEIGHT},setsar=1,fps=${FPS}${TPAD},format=yuv420p,settb=AVTB[body];[card][body]concat=n=2:v=1:a=0[cat];"
else
  INPUT_ARGS=(-i "$VIDEO")
  AUDIO_INDEX=1
  FILTER="[0:v]scale=${WIDTH}:${HEIGHT},setsar=1,fps=${FPS}${TPAD},format=yuv420p,settb=AVTB[cat];"
fi

if [ -f "$AUDIO" ]; then
  INPUT_ARGS+=(-i "$AUDIO")
  AUDIO_ARGS=(-map "${AUDIO_INDEX}:a:0" -c:a aac -b:a 160k -ar 48000)
else
  echo "[compose] no narration track, producing a silent video" >&2
  AUDIO_ARGS=()
fi

# The subtitles are burned in after the join, so their time codes line up
# with the final timeline: narrate.py has already moved them past the card.
if [ -n "$SUBTITLE_FILTER" ]; then
  FILTER="${FILTER}[cat]${SUBTITLE_FILTER}[vout]"
  SOURCE="[vout]"
else
  SOURCE="[cat]"
fi

echo "[compose] building $TARGET" >&2
"$FFMPEG" -y -hide_banner -loglevel warning \
  "${INPUT_ARGS[@]}" \
  -filter_complex "$FILTER" \
  -map "$SOURCE" \
  "${AUDIO_ARGS[@]}" \
  -c:v libx264 -preset medium -crf 20 -pix_fmt yuv420p \
  -movflags +faststart -shortest "$TARGET"

echo "[compose] wrote $TARGET" >&2
