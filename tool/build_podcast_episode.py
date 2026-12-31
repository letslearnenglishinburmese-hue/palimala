#!/usr/bin/env python3
"""Build a streaming-ready Pāḷi Podcast .m4a episode from per-line audio clips.

This script:
1. Finds all line-by-line audio clips in --clips-dir (sorted naturally, e.g.
   01.wav, 02.mp3, ...).
2. Normalizes each clip to 44.1 kHz mono PCM WAV (with optional loudness
   normalization so two speakers have balanced volume).
3. Stitches clips with sample-exact pauses between speaker turns and calculates
   exact startMs / endMs timestamps for every transcript line.
4. Encodes the final episode as streaming-ready Mono AAC (.m4a, faststart).
5. Computes durationMs, audioBytes, and audioSha256.
6. Optionally updates assets/pali_podcasts_manifest.json in place.

Usage:
  ./tool/build_podcast_episode.py \\
    --episode-id ep_beg_01 \\
    --clips-dir /path/to/ep_beg_01_clips \\
    --output-dir /path/to/output \\
    --update-manifest
"""

from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

AUDIO_EXTENSIONS = {".wav", ".mp3", ".m4a", ".aac", ".ogg", ".flac", ".opus"}
DEFAULT_R2_BASE_URL = (
    "https://pub-20dcb75baa7b42d7b9456f9816825fca.r2.dev/podcasts"
)
SAMPLE_RATE = 44100


def natural_sort_key(path: Path) -> list[object]:
    parts = re.split(r"(\d+)", path.name.lower())
    return [int(p) if p.isdigit() else p for p in parts]


def require_binary(name: str) -> str:
    found = shutil.which(name)
    if not found:
        sys.exit(f"Error: '{name}' is required but was not found on PATH.")
    return found


def run_cmd(cmd: list[str]) -> str:
    proc = subprocess.run(
        cmd,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    if proc.returncode != 0:
        sys.exit(
            f"Command failed ({proc.returncode}): {' '.join(cmd)}\n{proc.stderr}"
        )
    return proc.stdout.strip()


def normalize_clip_to_wav(
    ffmpeg: str,
    src: Path,
    dst: Path,
    normalize_loudness: bool,
) -> None:
    cmd = [ffmpeg, "-y", "-i", str(src), "-ac", "1", "-ar", str(SAMPLE_RATE)]
    if normalize_loudness:
        cmd += ["-af", "loudnorm=I=-16:TP=-1.5:LRA=11"]
    cmd += ["-c:a", "pcm_s16le", str(dst)]
    run_cmd(cmd)


def wav_duration_ms(wav_path: Path) -> float:
    with wave.open(str(wav_path), "rb") as wf:
        frames = wf.getnframes()
        rate = wf.getframerate()
        return (frames / rate) * 1000.0


def write_silence_wav(dst: Path, duration_ms: int) -> None:
    num_frames = int(round((duration_ms / 1000.0) * SAMPLE_RATE))
    with wave.open(str(dst), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)  # 16-bit PCM
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(b"\x00\x00" * num_frames)


def probe_duration_ms(ffprobe: str, audio_path: Path) -> int:
    out = run_cmd(
        [
            ffprobe,
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(audio_path),
        ]
    )
    return int(round(float(out) * 1000.0))


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def default_pause_for_level(level: int) -> int:
    if level == 1:
        return 900
    if level == 2:
        return 650
    return 550


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description=(
            "Stitch per-line Pāḷi Podcast clips into a single .m4a file "
            "and compute exact startMs/endMs timestamps + SHA-256."
        )
    )
    parser.add_argument(
        "--episode-id",
        required=True,
        help="Episode ID matching assets/pali_podcasts_manifest.json (e.g. ep_beg_01)",
    )
    parser.add_argument(
        "--clips-dir",
        required=True,
        type=Path,
        help="Directory containing per-line audio clips (e.g. 01.wav, 02.wav, ...)",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=None,
        help="Directory for output <episode_id>.m4a (defaults to <clips-dir>/out)",
    )
    parser.add_argument(
        "--manifest",
        type=Path,
        default=Path("assets/pali_podcasts_manifest.json"),
        help="Path to pali_podcasts_manifest.json",
    )
    parser.add_argument(
        "--pause-ms",
        type=int,
        default=None,
        help="Pause between lines in ms (default: 900 for L1, 650 for L2, 550 for L3)",
    )
    parser.add_argument(
        "--lead-silence-ms",
        type=int,
        default=300,
        help="Silence before first line in ms (default: 300)",
    )
    parser.add_argument(
        "--tail-silence-ms",
        type=int,
        default=500,
        help="Silence after last line in ms (default: 500)",
    )
    parser.add_argument(
        "--bitrate",
        default="64k",
        help="AAC mono bitrate (default: 64k)",
    )
    parser.add_argument(
        "--r2-base-url",
        default=DEFAULT_R2_BASE_URL,
        help=f"Base URL for Cloudflare R2 audioUrl (default: {DEFAULT_R2_BASE_URL})",
    )
    parser.add_argument(
        "--no-normalize",
        action="store_true",
        help="Skip FFmpeg loudnorm volume balancing between speakers",
    )
    parser.add_argument(
        "--update-manifest",
        action="store_true",
        help="Write timestamps, durationMs, audioUrl, audioBytes, and audioSha256 into --manifest",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    ffmpeg = require_binary("ffmpeg")
    ffprobe = require_binary("ffprobe")

    clips_dir: Path = args.clips_dir
    if not clips_dir.is_dir():
        sys.exit(f"Error: --clips-dir does not exist: {clips_dir}")

    clips = sorted(
        (
            p
            for p in clips_dir.iterdir()
            if p.is_file() and p.suffix.lower() in AUDIO_EXTENSIONS
        ),
        key=natural_sort_key,
    )
    if not clips:
        sys.exit(f"Error: No audio clips found in {clips_dir}")

    manifest_data = None
    episode_entry = None
    if args.manifest.is_file():
        manifest_data = json.loads(args.manifest.read_text(encoding="utf-8"))
        for ep in manifest_data.get("episodes", []):
            if ep.get("id") == args.episode_id:
                episode_entry = ep
                break

    if args.update_manifest and episode_entry is None:
        sys.exit(
            f"Error: Episode '{args.episode_id}' not found in {args.manifest}."
        )

    if episode_entry is not None:
        expected_lines = len(episode_entry.get("transcript", []))
        if expected_lines > 0 and len(clips) != expected_lines:
            sys.exit(
                f"Error: Found {len(clips)} audio clip(s) in {clips_dir}, "
                f"but episode '{args.episode_id}' has {expected_lines} transcript lines."
            )

    level = int(episode_entry.get("level", 1)) if episode_entry else 1
    pause_ms = (
        args.pause_ms
        if args.pause_ms is not None
        else default_pause_for_level(level)
    )

    out_dir: Path = args.output_dir or (clips_dir / "out")
    out_dir.mkdir(parents=True, exist_ok=True)
    output_m4a = out_dir / f"{args.episode_id}.m4a"

    timings: list[dict[str, int | str]] = []

    with tempfile.TemporaryDirectory(prefix="pali_podcast_") as tmp_str:
        tmp = Path(tmp_str)
        concat_segments: list[Path] = []
        cursor_ms = 0.0

        if args.lead_silence_ms > 0:
            lead_wav = tmp / "lead_silence.wav"
            write_silence_wav(lead_wav, args.lead_silence_ms)
            concat_segments.append(lead_wav)
            cursor_ms += args.lead_silence_ms

        pause_wav: Path | None = None
        if pause_ms > 0:
            pause_wav = tmp / "pause.wav"
            write_silence_wav(pause_wav, pause_ms)

        for idx, clip in enumerate(clips):
            norm_wav = tmp / f"clip_{idx:03d}.wav"
            normalize_clip_to_wav(
                ffmpeg,
                clip,
                norm_wav,
                normalize_loudness=not args.no_normalize,
            )
            dur_ms = wav_duration_ms(norm_wav)
            start_ms = int(round(cursor_ms))
            end_ms = int(round(cursor_ms + dur_ms))
            timings.append(
                {
                    "index": idx,
                    "clip": clip.name,
                    "startMs": start_ms,
                    "endMs": end_ms,
                }
            )
            concat_segments.append(norm_wav)
            cursor_ms += dur_ms

            if pause_wav is not None and idx < len(clips) - 1:
                concat_segments.append(pause_wav)
                cursor_ms += pause_ms

        if args.tail_silence_ms > 0:
            tail_wav = tmp / "tail_silence.wav"
            write_silence_wav(tail_wav, args.tail_silence_ms)
            concat_segments.append(tail_wav)
            cursor_ms += args.tail_silence_ms

        concat_list = tmp / "concat.txt"
        concat_list.write_text(
            "\n".join(f"file '{seg.as_posix()}'" for seg in concat_segments)
            + "\n",
            encoding="utf-8",
        )

        stitched_wav = tmp / "stitched.wav"
        run_cmd(
            [
                ffmpeg,
                "-y",
                "-f",
                "concat",
                "-safe",
                "0",
                "-i",
                str(concat_list),
                "-c",
                "copy",
                str(stitched_wav),
            ]
        )

        run_cmd(
            [
                ffmpeg,
                "-y",
                "-i",
                str(stitched_wav),
                "-c:a",
                "aac",
                "-b:a",
                args.bitrate,
                "-ac",
                "1",
                "-ar",
                str(SAMPLE_RATE),
                "-movflags",
                "+faststart",
                str(output_m4a),
            ]
        )

    duration_ms = probe_duration_ms(ffprobe, output_m4a)
    audio_bytes = output_m4a.stat().st_size
    audio_sha256 = sha256_file(output_m4a)
    r2_base = args.r2_base_url.rstrip("/")
    audio_url = f"{r2_base}/{args.episode_id}.m4a"

    if args.update_manifest and manifest_data is not None and episode_entry is not None:
        episode_entry["durationMs"] = duration_ms
        episode_entry["audioUrl"] = audio_url
        episode_entry["audioBytes"] = audio_bytes
        episode_entry["audioSha256"] = audio_sha256
        for idx, line in enumerate(episode_entry["transcript"]):
            line["startMs"] = timings[idx]["startMs"]
            line["endMs"] = timings[idx]["endMs"]

        manifest_data["version"] = (
            dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        )
        args.manifest.write_text(
            json.dumps(manifest_data, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    print(f"Episode ID:  {args.episode_id}")
    print(f"Output:      {output_m4a}")
    print(f"Pause:       {pause_ms} ms")
    print(f"durationMs:  {duration_ms}")
    print(f"audioBytes:  {audio_bytes}")
    print(f"audioSha256: {audio_sha256}")
    print(f"audioUrl:    {audio_url}")
    print(f"R2 key:      podcasts/{args.episode_id}.m4a")
    print("\nLine timestamps:")
    for t in timings:
        print(
            f"  [{t['index'] + 1:02d}] {t['clip']}: "
            f"{t['startMs']} ms -> {t['endMs']} ms"
        )
    if args.update_manifest:
        print(f"\nUpdated manifest: {args.manifest}")


if __name__ == "__main__":
    main()
