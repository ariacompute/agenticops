#!/usr/bin/env python3
"""Generate the Chinese voice-over and lay it over the recording.

Two modes:

  narrate.py              generate one audio file per narration line and write
                          out/audio/manifest.json with the duration of each.
  narrate.py --assemble   read out/timeline.json (when every line was actually
                          spoken) and build the final narration.wav, the
                          subtitle file and the written script.

The audio is placed on a single track: each line starts at the moment the
recorder began its action, so the voice and the pointer on screen agree.
"""

import argparse
import asyncio
import json
import os
import re
import shutil
import subprocess
import sys
import wave
from pathlib import Path

DEMO_DIR = Path(__file__).resolve().parent
SAMPLE_RATE = 24000
CHANNELS = 1
SAMPLE_WIDTH = 2  # 16 bit


def load_env(path: Path) -> dict:
    values = {}
    if not path.exists():
        return values
    for line in path.read_text(encoding="utf-8").splitlines():
        match = re.match(r'^([A-Z0-9_]+)="(.*)"$', line.strip())
        if match:
            values[match[1]] = match[2]
    return values


def die(message: str) -> None:
    print(f"[narrate] error: {message}", file=sys.stderr)
    sys.exit(1)


def ffmpeg_bin(env: dict) -> str:
    candidate = os.environ.get("DEMO_FFMPEG") or env.get("DEMO_FFMPEG")
    if candidate and Path(candidate).exists():
        return candidate
    found = shutil.which("ffmpeg")
    if found:
        return found
    die("ffmpeg not found; run demo/bootstrap.sh first")


def ffprobe_duration(ffmpeg: str, path: Path) -> float:
    """Read the duration of a media file through ffmpeg itself.

    ffprobe is not part of the static build, but ffmpeg prints the duration in
    its banner and exits with an error, which is enough to read it.
    """
    result = subprocess.run(
        [ffmpeg, "-hide_banner", "-i", str(path)],
        capture_output=True,
        text=True,
        check=False,
    )
    match = re.search(r"Duration: (\d+):(\d+):(\d+\.\d+)", result.stderr)
    if not match:
        return 0.0
    hours, minutes, seconds = match.groups()
    return int(hours) * 3600 + int(minutes) * 60 + float(seconds)


def decode_pcm(ffmpeg: str, path: Path) -> bytes:
    result = subprocess.run(
        [
            ffmpeg, "-hide_banner", "-loglevel", "error",
            "-i", str(path),
            "-f", "s16le", "-acodec", "pcm_s16le",
            "-ar", str(SAMPLE_RATE), "-ac", str(CHANNELS),
            "-",
        ],
        capture_output=True,
        check=False,
    )
    if result.returncode != 0:
        die(f"decoding {path.name} failed: {result.stderr.decode('utf-8', 'replace')[:300]}")
    return result.stdout


async def speak(text: str, voice: str, rate: str, out_path: Path, retries: int = 3) -> None:
    import edge_tts

    last_error = None
    for attempt in range(retries):
        try:
            communicate = edge_tts.Communicate(text, voice, rate=rate)
            await communicate.save(str(out_path))
            if out_path.exists() and out_path.stat().st_size > 0:
                return
        except Exception as error:  # network hiccups are common here
            last_error = error
            print(f"[narrate] retry {attempt + 1}/{retries} for {out_path.name}: {error}", file=sys.stderr)
            await asyncio.sleep(2 + attempt * 2)
    die(f"voice synthesis failed for {text[:24]!r}: {last_error}")


def slugify(key: str) -> str:
    return re.sub(r"[^a-zA-Z0-9._-]+", "-", key)


def generate(args, env: dict) -> None:
    ffmpeg = ffmpeg_bin(env)
    out_dir = Path(args.out)
    audio_dir = out_dir / "audio"
    audio_dir.mkdir(parents=True, exist_ok=True)

    narration = json.loads((DEMO_DIR / "narration.json").read_text(encoding="utf-8"))
    voice = args.voice
    rate = args.speed
    durations = {}
    files = {}

    manifest_path = audio_dir / "manifest.json"
    if args.key and manifest_path.exists():
        # Keep the lines that were not asked for, so a single rewording does
        # not cost a full re-synthesis.
        previous = json.loads(manifest_path.read_text(encoding="utf-8"))
        durations = dict(previous.get("durations", {}))
        files = dict(previous.get("files", {}))

    wanted = set(args.key or [])
    lines = {key: text for key, text in narration.items() if not wanted or key in wanted}
    if wanted:
        missing = wanted - set(narration)
        if missing:
            die(f"unknown narration key(s): {', '.join(sorted(missing))}")

    async def run() -> None:
        for index, (key, text) in enumerate(lines.items(), start=1):
            if key in files and (out_dir / files[key]).exists() and key not in wanted:
                print(f"[narrate] {key:<28} kept")
                continue
            target = audio_dir / f"{index:02d}-{slugify(key)}.mp3"
            await speak(text, voice, rate, target)
            duration = ffprobe_duration(ffmpeg, target)
            durations[key] = round(duration, 3)
            files[key] = os.path.relpath(target, out_dir)
            print(f"[narrate] {key:<28} {duration:6.2f}s  {text[:28]}")

    asyncio.run(run())

    manifest = {
        "voice": voice,
        "rate": rate,
        "durations": durations,
        "files": files,
        "total": round(sum(durations.values()), 2),
    }
    (audio_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"[narrate] {len(durations)} lines, {manifest['total']:.1f}s of speech")


def srt_timestamp(seconds: float) -> str:
    seconds = max(0.0, seconds)
    hours, rest = divmod(seconds, 3600)
    minutes, secs = divmod(rest, 60)
    return f"{int(hours):02d}:{int(minutes):02d}:{secs:06.3f}".replace(".", ",")


def title_offset(out_dir: Path, override: float | None, ffmpeg: str) -> float:
    """How long the title card runs, so the voice-over starts after it.

    The card is cut first and puts its length in out/title.json. Reading it
    here keeps the audio, the subtitles and the picture on one clock: the
    title is not a decoration in front of the film, it is part of the
    timeline.

    The clip itself is the authority. If the card is not there, compose.sh
    has nothing to prepend, so there must be no lead either -- otherwise the
    voice would walk in five seconds before the first frame appears.
    """
    if override is not None:
        return max(0.0, override)
    card = out_dir / "title.mp4"
    if not card.exists():
        return 0.0
    meta_path = out_dir / "title.json"
    if meta_path.exists():
        try:
            duration = float(json.loads(meta_path.read_text(encoding="utf-8")).get("duration", 0.0))
        except (ValueError, TypeError):
            duration = 0.0
        if duration > 0:
            return duration
    # The card survived without its note; the file itself still knows.
    return round(ffprobe_duration(ffmpeg, card), 3)


def assemble(args, env: dict) -> None:
    ffmpeg = ffmpeg_bin(env)
    out_dir = Path(args.out)
    timeline_path = out_dir / "timeline.json"
    if not timeline_path.exists():
        die("out/timeline.json is missing; run record.mjs first")
    timeline = json.loads(timeline_path.read_text(encoding="utf-8"))
    manifest_path = out_dir / "audio" / "manifest.json"
    if not manifest_path.exists():
        die("out/audio/manifest.json is missing; run narrate.py first")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))

    beats = [beat for beat in timeline["beats"] if beat.get("line")]
    if not beats:
        die("the timeline has no spoken lines")

    # The title card plays before the first word, so every line, every cue
    # and the whole track move by the same amount.
    lead = title_offset(out_dir, args.title_offset, ffmpeg)

    video = out_dir / "video.webm"
    video_duration = ffprobe_duration(ffmpeg, video) if video.exists() else 0.0
    wall_span = max(beat["end"] for beat in beats)
    # The recording runs a little longer than the last action: the tail is the
    # page settling. A correction beyond a few percent means the timeline and
    # the file disagree, and stretching the audio would be worse than the drift.
    scale = 1.0
    if video_duration > 0 and wall_span > 0:
        ratio = video_duration / wall_span
        if 0.95 <= ratio <= 1.05:
            scale = ratio
    # The last sentence can outlast the recorded page settling. Size the
    # track from the speech as well as the picture, otherwise the final words
    # are silently cut before compose sees the audio.
    spoken_ends = [
        beat["start"] * scale + lead + manifest["durations"].get(beat["key"], 0.0) + 0.35
        for beat in beats
        if (out_dir / manifest["files"][beat["key"]]).exists()
    ]
    total = max(video_duration + 1.0 + lead, max(spoken_ends, default=0.0) + 0.5)

    frame_size = SAMPLE_WIDTH * CHANNELS
    total_frames = int(total * SAMPLE_RATE)
    track = bytearray(total_frames * frame_size)

    srt_lines = []
    script_lines = [
        "# AgentHub 演示旁白稿",
        "",
        f"- 目标站点：{timeline.get('baseUrl', '')}",
        f"- 配音：{manifest.get('voice', '')}（语速 {manifest.get('rate', '')}）",
        f"- 视频时长：{video_duration:.1f}s",
        f"- 片头：{lead:.1f}s",
        "",
        "| 时间码 | 场景 | 旁白 |",
        "| --- | --- | --- |",
    ]

    # Place every line at the moment its action starts.
    placed = []
    for beat in beats:
        key = beat["key"]
        audio_file = out_dir / manifest["files"][key]
        if not audio_file.exists():
            print(f"[narrate] missing audio for {key}, skipped", file=sys.stderr)
            continue
        placed.append((beat, audio_file))

    for index, (beat, audio_file) in enumerate(placed, start=1):
        key = beat["key"]
        pcm = decode_pcm(ffmpeg, audio_file)
        start = beat["start"] * scale + lead
        duration = manifest["durations"].get(key, 0.0)
        offset = int(start * SAMPLE_RATE) * frame_size
        end = offset + len(pcm)
        if offset >= len(track):
            continue
        track[offset : min(end, len(track))] = pcm[: max(0, min(end, len(track)) - offset)]

        # The caption stays until the next line starts: an action that takes
        # longer than its sentence should not leave the screen bare.
        spoken_end = start + duration + 0.35
        next_start = (placed[index][0]["start"] * scale + lead) if index < len(placed) else spoken_end
        subtitle_end = max(spoken_end, next_start)
        srt_lines.append(
            f"{index}\n{srt_timestamp(start)} --> {srt_timestamp(subtitle_end)}\n{beat['line']}\n"
        )
        script_lines.append(
            f"| {srt_timestamp(start)} | {beat.get('label', '')} | {beat['line']} |"
        )

    wav_path = out_dir / "narration.wav"
    with wave.open(str(wav_path), "wb") as handle:
        handle.setnchannels(CHANNELS)
        handle.setsampwidth(SAMPLE_WIDTH)
        handle.setframerate(SAMPLE_RATE)
        handle.writeframes(bytes(track))

    (out_dir / "agenthub-demo.srt").write_text("\n".join(srt_lines), encoding="utf-8")
    (out_dir / "narration.md").write_text("\n".join(script_lines) + "\n", encoding="utf-8")
    print(
        f"[narrate] assembled {wav_path.name} ({total:.1f}s), "
        f"{len(srt_lines)} subtitle cues, scale {scale:.4f}"
    )


def main() -> None:
    parser = argparse.ArgumentParser(description="AgentHub demo voice-over and subtitles")
    parser.add_argument("--out", default=os.environ.get("DEMO_OUT", str(DEMO_DIR / "out")))
    parser.add_argument("--voice", default=os.environ.get("DEMO_VOICE", "zh-CN-XiaoxiaoNeural"))
    parser.add_argument("--speed", default=os.environ.get("DEMO_SPEED", "-5%"))
    parser.add_argument(
        "--assemble",
        action="store_true",
        help="build narration.wav, the subtitle file and the script from timeline.json",
    )
    parser.add_argument(
        "--title-offset",
        type=float,
        default=None,
        help="seconds the title card runs before the first line (default: read out/title.json)",
    )
    parser.add_argument(
        "--key",
        action="append",
        help="regenerate only this narration line (repeatable)",
    )
    args = parser.parse_args()
    env = load_env(DEMO_DIR / ".demo-env")
    if args.assemble:
        assemble(args, env)
    else:
        generate(args, env)


if __name__ == "__main__":
    main()
