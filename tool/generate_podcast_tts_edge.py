#!/usr/bin/env python3
"""Generate Pāḷi Podcast audio episodes automatically via free Edge Neural TTS.

Uses Marathi & Hindi Devanagari Neural voices (including authentic retroflex
'ळ' / 'ḷ' pronunciation), caches per-line MP3 clips for fast re-runs, and
invokes tool/build_podcast_episode.py to stitch each episode into a
streaming-ready .m4a with exact startMs/endMs and SHA-256.

No API key or billing account required.
"""

from __future__ import annotations

import argparse
import asyncio
import json
import subprocess
import sys
from pathlib import Path

import edge_tts

DEFAULT_MANIFEST = Path("assets/pali_podcasts_manifest.json")
DEFAULT_WORK_DIR = Path("build/podcast_edge_clips")
DEFAULT_OUTPUT_DIR = Path("build/podcasts_m4a")
BUILDER_SCRIPT = Path("tool/build_podcast_episode.py")

# Distinct, natural Devanagari Neural voices (Marathi natively supports ळ / ḷ)
SPEAKER_VOICES: dict[str, str] = {
    "vimala": "mr-IN-ManoharNeural",
    "kalyani": "mr-IN-AarohiNeural",
    "ananda": "mr-IN-ManoharNeural",
    "sumedha": "hi-IN-MadhurNeural",
}
FALLBACK_VOICES = [
    "mr-IN-ManoharNeural",
    "mr-IN-AarohiNeural",
    "hi-IN-MadhurNeural",
    "hi-IN-SwaraNeural",
]


def level_rate(level: int) -> str:
    if level == 1:
        return "-16%"  # Slow & clear for beginners
    if level == 2:
        return "-6%"  # Natural intermediate pace
    return "+0%"  # Natural advanced pace


def roman_pali_to_devanagari(text: str) -> str:
    """Convert standard Romanized Pāḷi to Devanagari for phonetic Indic TTS."""
    vowels_ind = {
        "ā": "आ",
        "ī": "ई",
        "ū": "ऊ",
        "a": "अ",
        "i": "इ",
        "u": "उ",
        "e": "ए",
        "o": "ओ",
    }
    vowels_matra = {
        "ā": "ा",
        "ī": "ी",
        "ū": "ू",
        "a": "",
        "i": "ि",
        "u": "ु",
        "e": "े",
        "o": "ो",
    }
    consonants = [
        ("kh", "ख"),
        ("gh", "घ"),
        ("ch", "छ"),
        ("jh", "झ"),
        ("ṭh", "ठ"),
        ("ḍh", "ढ"),
        ("th", "थ"),
        ("dh", "ध"),
        ("ph", "फ"),
        ("bh", "भ"),
        ("k", "क"),
        ("g", "ग"),
        ("ṅ", "ङ"),
        ("c", "च"),
        ("j", "ज"),
        ("ñ", "ञ"),
        ("ṭ", "ट"),
        ("ḍ", "ड"),
        ("ṇ", "ण"),
        ("t", "त"),
        ("d", "द"),
        ("n", "न"),
        ("p", "प"),
        ("b", "ब"),
        ("m", "म"),
        ("y", "य"),
        ("r", "र"),
        ("l", "ल"),
        ("ḷ", "ळ"),
        ("v", "व"),
        ("s", "स"),
        ("h", "ह"),
    ]
    s = text.lower().replace("ṃ", "ṁ")
    out: list[str] = []
    i = 0
    n = len(s)
    while i < n:
        ch = s[i]
        if ch == "ṁ":
            out.append("ं")
            i += 1
            continue
        matched_c = None
        for rom, dev in consonants:
            if s.startswith(rom, i):
                matched_c = (rom, dev)
                break
        if matched_c is not None:
            rom, dev = matched_c
            i += len(rom)
            if i < n and s[i] in vowels_matra:
                out.append(dev + vowels_matra[s[i]])
                i += 1
            else:
                out.append(dev + "्")
            continue
        if ch in vowels_ind:
            out.append(vowels_ind[ch])
            i += 1
            continue
        out.append(ch)
        i += 1
    return "".join(out)


def pick_voice(speaker_id: str, speaker_index: int) -> str:
    key = speaker_id.strip().lower()
    if key in SPEAKER_VOICES:
        return SPEAKER_VOICES[key]
    return FALLBACK_VOICES[speaker_index % len(FALLBACK_VOICES)]


async def synthesize_line_edge(
    text_devanagari: str,
    voice: str,
    rate: str,
    dst_mp3: Path,
    max_retries: int = 8,
) -> None:
    for attempt in range(1, max_retries + 1):
        try:
            communicate = edge_tts.Communicate(
                text=text_devanagari,
                voice=voice,
                rate=rate,
                connect_timeout=30,
                receive_timeout=60,
            )
            await communicate.save(str(dst_mp3))
            if dst_mp3.is_file() and dst_mp3.stat().st_size > 0:
                return
            raise RuntimeError("Empty audio output from edge-tts")
        except Exception as err:
            if attempt < max_retries:
                wait_s = min(15, 2 * attempt)
                print(
                    f"    [Retry {attempt}/{max_retries}] {err}; waiting {wait_s}s..."
                )
                await asyncio.sleep(wait_s)
                continue
            raise


def build_episode(
    episode_id: str,
    clips_dir: Path,
    output_dir: Path,
    manifest: Path,
    update_manifest: bool,
    r2_base_url: str | None,
) -> None:
    cmd = [
        sys.executable,
        str(BUILDER_SCRIPT),
        "--episode-id",
        episode_id,
        "--clips-dir",
        str(clips_dir),
        "--output-dir",
        str(output_dir),
        "--manifest",
        str(manifest),
    ]
    if update_manifest:
        cmd.append("--update-manifest")
    if r2_base_url:
        cmd += ["--r2-base-url", r2_base_url]

    proc = subprocess.run(cmd)
    if proc.returncode != 0:
        sys.exit(f"Error: build_podcast_episode.py failed for {episode_id}")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="Auto-generate Pāḷi Podcast .m4a episodes via Edge Neural TTS."
    )
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--episode-id", help="Single episode ID (e.g. ep_beg_01)")
    group.add_argument("--all", action="store_true", help="Generate all episodes")
    parser.add_argument(
        "--manifest",
        type=Path,
        default=DEFAULT_MANIFEST,
    )
    parser.add_argument(
        "--work-dir",
        type=Path,
        default=DEFAULT_WORK_DIR,
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=DEFAULT_OUTPUT_DIR,
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Regenerate clips even if cached clips exist",
    )
    parser.add_argument(
        "--update-manifest",
        action="store_true",
        help="Update manifest with exact timestamps, audioUrl, bytes & SHA-256",
    )
    parser.add_argument(
        "--r2-base-url",
        default=None,
        help="Optional custom Cloudflare R2 base URL",
    )
    return parser.parse_args()


async def run_all(args: argparse.Namespace) -> None:
    if not args.manifest.is_file():
        sys.exit(f"Error: Manifest not found: {args.manifest}")

    manifest_data = json.loads(args.manifest.read_text(encoding="utf-8"))
    episodes = manifest_data.get("episodes", [])
    if args.all:
        targets = episodes
    else:
        targets = [ep for ep in episodes if ep.get("id") == args.episode_id]
        if not targets:
            sys.exit(
                f"Error: Episode '{args.episode_id}' not found in {args.manifest}"
            )

    for ep in targets:
        ep_id = ep["id"]
        level = int(ep.get("level", 1))
        rate = level_rate(level)
        transcript = ep.get("transcript", [])
        speakers = ep.get("speakers", [])
        speaker_order = {s.get("id", ""): idx for idx, s in enumerate(speakers)}

        ep_clips_dir = args.work_dir / ep_id
        ep_clips_dir.mkdir(parents=True, exist_ok=True)

        print(
            f"\n=== Generating {ep_id} ({ep.get('titleRoman', '')}) "
            f"[{len(transcript)} lines, Level {level}, rate {rate}] ==="
        )

        sem = asyncio.Semaphore(3)

        async def process_line(idx: int, line: dict) -> None:
            clip_path = ep_clips_dir / f"{idx + 1:02d}.mp3"
            speaker_id = line.get("speakerId", "")
            voice = pick_voice(speaker_id, speaker_order.get(speaker_id, idx))
            pali_roman = line.get("paliRoman", "").strip()
            pali_deva = roman_pali_to_devanagari(pali_roman)

            if clip_path.is_file() and clip_path.stat().st_size > 0 and not args.force:
                print(
                    f"  [{idx + 1:02d}/{len(transcript):02d}] Cached ({voice}): "
                    f"{pali_roman[:50]}"
                )
                return

            async with sem:
                print(
                    f"  [{idx + 1:02d}/{len(transcript):02d}] Synthesizing ({voice}): "
                    f"{pali_roman[:50]}"
                )
                await synthesize_line_edge(
                    text_devanagari=pali_deva,
                    voice=voice,
                    rate=rate,
                    dst_mp3=clip_path,
                )

        await asyncio.gather(
            *(process_line(idx, line) for idx, line in enumerate(transcript))
        )

        print(f"--- Stitching {ep_id}.m4a with FFmpeg ---")
        build_episode(
            episode_id=ep_id,
            clips_dir=ep_clips_dir,
            output_dir=args.output_dir,
            manifest=args.manifest,
            update_manifest=args.update_manifest,
            r2_base_url=args.r2_base_url,
        )

    print(f"\nAll done! Output .m4a files are in: {args.output_dir}")


def main() -> None:
    args = parse_args()
    asyncio.run(run_all(args))


if __name__ == "__main__":
    main()
