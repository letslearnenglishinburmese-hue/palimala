#!/usr/bin/env python3
"""Generate Pāḷi Podcast audio episodes automatically via Gemini 2.5 Flash TTS.

Reads episodes from assets/pali_podcasts_manifest.json, generates one WAV clip
per transcript line using distinct prebuilt voices per speaker, caches clips on
disk for safe resume, and invokes tool/build_podcast_episode.py to stitch each
episode into a streaming-ready .m4a with exact startMs/endMs and SHA-256.

Requires:
  - GEMINI_API_KEY environment variable (from Google AI Studio)
  - ffmpeg & ffprobe on PATH

Examples:
  export GEMINI_API_KEY="AIza..."

  # Generate & build a single episode first (recommended to verify voice quality)
  ./tool/generate_podcast_tts_gemini.py --episode-id ep_beg_01 --update-manifest

  # Generate & build all episodes in the manifest
  ./tool/generate_podcast_tts_gemini.py --all --update-manifest
"""

from __future__ import annotations

import argparse
import base64
import datetime as dt
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
import wave
from pathlib import Path

DEFAULT_R2_BASE_URL = (
    "https://pub-20dcb75baa7b42d7b9456f9816825fca.r2.dev/podcasts"
)

DEFAULT_MODEL = "gemini-2.5-flash-preview-tts"
DEFAULT_MANIFEST = Path("assets/pali_podcasts_manifest.json")
DEFAULT_WORK_DIR = Path("build/podcast_tts_clips")
DEFAULT_OUTPUT_DIR = Path("build/podcasts_m4a")
BUILDER_SCRIPT = Path("tool/build_podcast_episode.py")

SPEAKER_VOICES: dict[str, str] = {
    "vimala": "Puck",
    "kalyani": "Kore",
    "ananda": "Charon",
    "sumedha": "Fenrir",
}
FALLBACK_VOICES = ["Puck", "Kore", "Charon", "Fenrir", "Aoede"]


def level_style_prefix(level: int) -> str:
    if level == 1:
        return "Say slowly and clearly"
    if level == 2:
        return "Say naturally and clearly"
    return "Say calmly and clearly"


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


def parse_sample_rate(mime_type: str) -> int:
    match = re.search(r"rate=(\d+)", mime_type)
    return int(match.group(1)) if match else 24000


def write_pcm_to_wav(pcm_bytes: bytes, dst: Path, sample_rate: int) -> None:
    with wave.open(str(dst), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)  # 16-bit signed PCM (L16)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm_bytes)


def synthesize_line_gemini(
    api_key: str,
    model: str,
    text: str,
    voice_name: str,
    level: int,
    dst_wav: Path,
    script: str = "devanagari",
    max_retries: int = 5,
) -> None:
    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{model}:generateContent"
    )
    deva_text = roman_pali_to_devanagari(text)
    style = level_style_prefix(level)
    if script == "roman":
        prompt_variants = [
            f"{style}: {text}",
            text,
            f"{style}: {deva_text}",
            deva_text,
        ]
    else:
        prompt_variants = [
            f"{style}: {deva_text}",
            deva_text,
            f"{style}: {text}",
            text,
        ]

    for attempt in range(1, max_retries + 1):
        prompt = prompt_variants[min(attempt - 1, len(prompt_variants) - 1)]
        payload = {
            "contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {
                "responseModalities": ["AUDIO"],
                "speechConfig": {
                    "voiceConfig": {
                        "prebuiltVoiceConfig": {
                            "voiceName": voice_name,
                        }
                    }
                },
            },
        }
        body = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(
            url,
            data=body,
            headers={
                "Content-Type": "application/json",
                "x-goog-api-key": api_key,
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                raw = resp.read().decode("utf-8")
            data = json.loads(raw)
            candidates = data.get("candidates") or []
            if not candidates:
                raise RuntimeError(f"Empty candidates in Gemini response: {raw[:300]}")
            parts = candidates[0].get("content", {}).get("parts") or []
            inline = None
            for part in parts:
                if "inlineData" in part:
                    inline = part["inlineData"]
                    break
            if not inline or "data" not in inline:
                finish_reason = candidates[0].get("finishReason", "UNKNOWN")
                if attempt < max_retries:
                    print(
                        f"    [finishReason={finish_reason}] Retrying with "
                        f"alternate prompt (attempt {attempt + 1}/{max_retries})..."
                    )
                    time.sleep(1.5)
                    continue
                raise RuntimeError(
                    f"No audio inlineData (finishReason={finish_reason}): {raw[:300]}"
                )

            mime_type = str(inline.get("mimeType", "audio/L16;rate=24000"))
            audio_bytes = base64.b64decode(inline["data"])

            if "l16" in mime_type.lower() or "pcm" in mime_type.lower():
                rate = parse_sample_rate(mime_type)
                write_pcm_to_wav(audio_bytes, dst_wav, rate)
            else:
                dst_wav.write_bytes(audio_bytes)
            return
        except urllib.error.HTTPError as err:
            err_body = err.read().decode("utf-8", errors="replace")
            if err.code in (429, 500, 503) and attempt < max_retries:
                wait_s = min(60, 4 * (2 ** (attempt - 1)))
                print(
                    f"    [HTTP {err.code}] Rate-limited/busy; retrying in {wait_s}s "
                    f"(attempt {attempt}/{max_retries})..."
                )
                time.sleep(wait_s)
                continue
            raise RuntimeError(
                f"Gemini TTS HTTP {err.code}: {err_body[:400]}"
            ) from err
        except (urllib.error.URLError, TimeoutError) as err:
            if attempt < max_retries:
                wait_s = 3 * attempt
                print(
                    f"    [Network error] {err}; retrying in {wait_s}s "
                    f"(attempt {attempt}/{max_retries})..."
                )
                time.sleep(wait_s)
                continue
            raise


def ascii_speaker_tag(speaker_id: str) -> str:
    cleaned = re.sub(r"[^a-zA-Z0-9]", "", speaker_id).strip()
    return cleaned.capitalize() if cleaned else "Speaker"


def synthesize_episode_multispeaker_gemini(
    api_key: str,
    model: str,
    episode: dict,
    dst_wav: Path,
    script: str = "devanagari",
    max_retries: int = 4,
) -> None:
    """Generate an entire 2-speaker episode in ONE Gemini TTS API request."""
    url = (
        f"https://generativelanguage.googleapis.com/v1beta/models/"
        f"{model}:generateContent"
    )
    speakers = episode.get("speakers", [])
    transcript = episode.get("transcript", [])
    level = int(episode.get("level", 1))

    speaker_tags: dict[str, str] = {}
    speaker_configs: list[dict] = []
    for idx, s in enumerate(speakers[:2]):
        sid = s.get("id", f"speaker{idx + 1}")
        tag = ascii_speaker_tag(sid)
        speaker_tags[sid] = tag
        speaker_configs.append(
            {
                "speaker": tag,
                "voiceConfig": {
                    "prebuiltVoiceConfig": {
                        "voiceName": pick_voice(sid, idx),
                    }
                },
            }
        )

    tag_names = " and ".join(cfg["speaker"] for cfg in speaker_configs)
    pace = (
        "slowly and clearly"
        if level == 1
        else ("naturally and clearly" if level == 2 else "calmly and clearly")
    )

    def build_dialogue(use_deva: bool) -> str:
        lines_out = []
        for line in transcript:
            sid = line.get("speakerId", "")
            tag = speaker_tags.get(sid, speaker_configs[0]["speaker"])
            txt = line.get("paliRoman", "").strip()
            # Strip quotes/dashes in TTS prompt only (prevents finishReason=OTHER)
            txt = txt.replace('"', "").replace("“", "").replace("”", "").replace("—", ",")
            if use_deva:
                txt = roman_pali_to_devanagari(txt)
            lines_out.append(f"{tag}: {txt}")
        return "\n".join(lines_out)

    deva_dialogue = build_dialogue(True)
    roman_dialogue = build_dialogue(False)
    if script == "roman":
        prompt_variants = [
            f"TTS the following conversation between {tag_names} {pace}:\n{roman_dialogue}",
            roman_dialogue,
            f"TTS the following conversation between {tag_names} {pace}:\n{deva_dialogue}",
            deva_dialogue,
        ]
    else:
        prompt_variants = [
            f"TTS the following conversation between {tag_names} {pace}:\n{deva_dialogue}",
            deva_dialogue,
            f"TTS the following conversation between {tag_names} {pace}:\n{roman_dialogue}",
            roman_dialogue,
        ]

    for attempt in range(1, max_retries + 1):
        prompt = prompt_variants[min(attempt - 1, len(prompt_variants) - 1)]
        payload = {
            "contents": [{"parts": [{"text": prompt}]}],
            "generationConfig": {
                "responseModalities": ["AUDIO"],
                "speechConfig": {
                    "multiSpeakerVoiceConfig": {
                        "speakerVoiceConfigs": speaker_configs,
                    }
                },
            },
        }
        body = json.dumps(payload).encode("utf-8")
        req = urllib.request.Request(
            url,
            data=body,
            headers={
                "Content-Type": "application/json",
                "x-goog-api-key": api_key,
            },
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                raw = resp.read().decode("utf-8")
            data = json.loads(raw)
            candidates = data.get("candidates") or []
            if not candidates:
                raise RuntimeError(f"Empty candidates: {raw[:300]}")
            parts = candidates[0].get("content", {}).get("parts") or []
            inline = next((p["inlineData"] for p in parts if "inlineData" in p), None)
            if not inline or "data" not in inline:
                finish_reason = candidates[0].get("finishReason", "UNKNOWN")
                if attempt < max_retries:
                    print(
                        f"    [finishReason={finish_reason}] Retrying with "
                        f"alternate prompt (attempt {attempt + 1}/{max_retries})..."
                    )
                    time.sleep(2.0)
                    continue
                raise RuntimeError(
                    f"No audio inlineData (finishReason={finish_reason}): {raw[:300]}"
                )

            mime_type = str(inline.get("mimeType", "audio/L16;rate=24000"))
            audio_bytes = base64.b64decode(inline["data"])
            if "l16" in mime_type.lower() or "pcm" in mime_type.lower():
                write_pcm_to_wav(audio_bytes, dst_wav, parse_sample_rate(mime_type))
            else:
                dst_wav.write_bytes(audio_bytes)
            return
        except urllib.error.HTTPError as err:
            err_body = err.read().decode("utf-8", errors="replace")
            if err.code in (429, 500, 503) and attempt < max_retries:
                wait_s = min(65, 10 * attempt)
                print(
                    f"    [HTTP {err.code}] Rate-limited/busy; retrying in {wait_s}s "
                    f"(attempt {attempt}/{max_retries})..."
                )
                time.sleep(wait_s)
                continue
            raise RuntimeError(
                f"Gemini TTS HTTP {err.code}: {err_body[:400]}"
            ) from err
        except (urllib.error.URLError, TimeoutError) as err:
            if attempt < max_retries:
                wait_s = 4 * attempt
                print(
                    f"    [Network error] {err}; retrying in {wait_s}s "
                    f"(attempt {attempt}/{max_retries})..."
                )
                time.sleep(wait_s)
                continue
            raise


def detect_silence_midpoints_ms(ffmpeg: str, wav_path: Path) -> list[int]:
    proc = subprocess.run(
        [
            ffmpeg,
            "-i",
            str(wav_path),
            "-af",
            "silencedetect=noise=-32dB:d=0.30",
            "-f",
            "null",
            "-",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
    )
    midpoints: list[int] = []
    start_s: float | None = None
    for line in proc.stderr.splitlines():
        m_start = re.search(r"silence_start:\s*([0-9.]+)", line)
        if m_start:
            start_s = float(m_start.group(1))
        m_end = re.search(r"silence_end:\s*([0-9.]+)", line)
        if m_end and start_s is not None:
            end_s = float(m_end.group(1))
            midpoints.append(int(round(((start_s + end_s) / 2.0) * 1000.0)))
            start_s = None
    return midpoints


def align_transcript_timestamps(
    transcript: list[dict],
    total_ms: int,
    silence_mids: list[int],
) -> list[tuple[int, int]]:
    n = len(transcript)
    if n == 0:
        return []
    weights = [max(8, len(line.get("paliRoman", ""))) for line in transcript]
    total_weight = sum(weights)

    boundaries = [0]
    cum = 0
    for i in range(n - 1):
        cum += weights[i]
        target_ms = int(round((cum / total_weight) * total_ms))
        window = max(1200, int(total_ms * 0.12))
        prev_b = boundaries[-1] + 500
        candidates = [
            m for m in silence_mids if prev_b <= m <= total_ms - 500 and abs(m - target_ms) <= window
        ]
        if candidates:
            chosen = min(candidates, key=lambda m: abs(m - target_ms))
        else:
            chosen = max(prev_b, min(total_ms - 500, target_ms))
        boundaries.append(chosen)
    boundaries.append(total_ms)
    return [(boundaries[i], boundaries[i + 1]) for i in range(n)]


def encode_multispeaker_episode(
    episode: dict,
    src_wav: Path,
    output_dir: Path,
    manifest_path: Path,
    manifest_data: dict,
    update_manifest: bool,
    r2_base_url: str | None,
) -> None:
    ffmpeg = shutil.which("ffmpeg")
    ffprobe = shutil.which("ffprobe")
    if not ffmpeg or not ffprobe:
        sys.exit("Error: ffmpeg and ffprobe are required on PATH.")

    ep_id = episode["id"]
    output_dir.mkdir(parents=True, exist_ok=True)
    output_m4a = output_dir / f"{ep_id}.m4a"

    with tempfile.TemporaryDirectory(prefix="pali_ms_") as tmp_str:
        norm_wav = Path(tmp_str) / f"{ep_id}.wav"
        subprocess.run(
            [
                ffmpeg,
                "-y",
                "-i",
                str(src_wav),
                "-ac",
                "1",
                "-ar",
                "44100",
                "-af",
                "loudnorm=I=-16:TP=-1.5:LRA=11",
                "-c:a",
                "pcm_s16le",
                str(norm_wav),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        silence_mids = detect_silence_midpoints_ms(ffmpeg, norm_wav)
        subprocess.run(
            [
                ffmpeg,
                "-y",
                "-i",
                str(norm_wav),
                "-c:a",
                "aac",
                "-b:a",
                "64k",
                "-ac",
                "1",
                "-ar",
                "44100",
                "-movflags",
                "+faststart",
                str(output_m4a),
            ],
            check=True,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )

    probe_out = subprocess.check_output(
        [
            ffprobe,
            "-v",
            "error",
            "-show_entries",
            "format=duration",
            "-of",
            "default=noprint_wrappers=1:nokey=1",
            str(output_m4a),
        ],
        text=True,
    ).strip()
    duration_ms = int(round(float(probe_out) * 1000.0))
    audio_bytes = output_m4a.stat().st_size
    h = hashlib.sha256()
    with output_m4a.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    audio_sha256 = h.hexdigest()

    r2_base = (r2_base_url or DEFAULT_R2_BASE_URL).rstrip("/")
    audio_url = f"{r2_base}/{ep_id}.m4a"
    transcript = episode.get("transcript", [])
    ranges = align_transcript_timestamps(transcript, duration_ms, silence_mids)

    if update_manifest:
        episode["durationMs"] = duration_ms
        episode["audioUrl"] = audio_url
        episode["audioBytes"] = audio_bytes
        episode["audioSha256"] = audio_sha256
        for idx, (s_ms, e_ms) in enumerate(ranges):
            transcript[idx]["startMs"] = s_ms
            transcript[idx]["endMs"] = e_ms
        manifest_data["version"] = (
            dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        )
        manifest_path.write_text(
            json.dumps(manifest_data, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    print(f"Episode ID:  {ep_id} (Multi-Speaker 1-call)")
    print(f"Output:      {output_m4a}")
    print(f"durationMs:  {duration_ms}")
    print(f"audioBytes:  {audio_bytes}")
    print(f"audioSha256: {audio_sha256}")
    print(f"audioUrl:    {audio_url}")
    if update_manifest:
        print(f"Updated manifest: {manifest_path}")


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
        description="Auto-generate Pāḷi Podcast .m4a episodes via Gemini TTS."
    )
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument(
        "--episode-id",
        help="Single episode ID to generate (e.g. ep_beg_01)",
    )
    group.add_argument(
        "--all",
        action="store_true",
        help="Generate all episodes in the manifest",
    )
    parser.add_argument(
        "--manifest",
        type=Path,
        default=DEFAULT_MANIFEST,
        help=f"Manifest JSON path (default: {DEFAULT_MANIFEST})",
    )
    parser.add_argument(
        "--work-dir",
        type=Path,
        default=DEFAULT_WORK_DIR,
        help=f"Per-line WAV cache directory (default: {DEFAULT_WORK_DIR})",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=DEFAULT_OUTPUT_DIR,
        help=f"Final .m4a output directory (default: {DEFAULT_OUTPUT_DIR})",
    )
    parser.add_argument(
        "--model",
        default=DEFAULT_MODEL,
        help=f"Gemini TTS model name (default: {DEFAULT_MODEL})",
    )
    parser.add_argument(
        "--delay-sec",
        type=float,
        default=2.0,
        help="Delay between Gemini TTS requests in seconds (default: 2.0)",
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Re-generate WAV clips even if cached clips already exist",
    )
    parser.add_argument(
        "--update-manifest",
        action="store_true",
        help="Update assets/pali_podcasts_manifest.json with exact timestamps & SHA-256",
    )
    parser.add_argument(
        "--script",
        choices=["devanagari", "roman"],
        default="devanagari",
        help="Input script sent to Gemini TTS (default: devanagari for accurate Pāḷi phonetics)",
    )
    parser.add_argument(
        "--multi-speaker",
        action="store_true",
        help="Generate each episode in 1 single API call (6 episodes = 6 calls, fits Free Tier!)",
    )
    parser.add_argument(
        "--r2-base-url",
        default=None,
        help="Optional custom Cloudflare R2 base URL",
    )
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        sys.exit(
            "Error: GEMINI_API_KEY environment variable is not set.\n"
            'Run: export GEMINI_API_KEY="your-api-key-here"'
        )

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

    for ep_idx, ep in enumerate(targets):
        ep_id = ep["id"]
        level = int(ep.get("level", 1))
        transcript = ep.get("transcript", [])
        speakers = ep.get("speakers", [])
        speaker_order = {
            s.get("id", ""): idx for idx, s in enumerate(speakers)
        }

        if args.multi_speaker:
            args.work_dir.mkdir(parents=True, exist_ok=True)
            ms_wav = args.work_dir / f"{ep_id}_multispeaker.wav"
            print(
                f"\n=== Generating {ep_id} ({ep.get('titleRoman', '')}) "
                f"[Multi-Speaker 1-call, Level {level}] ==="
            )
            if ms_wav.is_file() and ms_wav.stat().st_size > 0 and not args.force:
                print(f"  Cached: {ms_wav}")
            else:
                synthesize_episode_multispeaker_gemini(
                    api_key=api_key,
                    model=args.model,
                    episode=ep,
                    dst_wav=ms_wav,
                    script=args.script,
                )
                if ep_idx < len(targets) - 1:
                    wait_s = max(args.delay_sec, 22.0)
                    print(f"  Waiting {wait_s:.0f}s before next episode (Free Tier RPM)...")
                    time.sleep(wait_s)
            encode_multispeaker_episode(
                episode=ep,
                src_wav=ms_wav,
                output_dir=args.output_dir,
                manifest_path=args.manifest,
                manifest_data=manifest_data,
                update_manifest=args.update_manifest,
                r2_base_url=args.r2_base_url,
            )
            continue

        ep_clips_dir = args.work_dir / ep_id
        ep_clips_dir.mkdir(parents=True, exist_ok=True)

        print(
            f"\n=== Generating {ep_id} ({ep.get('titleRoman', '')}) "
            f"[{len(transcript)} lines, Level {level}] ==="
        )

        for idx, line in enumerate(transcript):
            clip_path = ep_clips_dir / f"{idx + 1:02d}.wav"
            speaker_id = line.get("speakerId", "")
            voice = pick_voice(speaker_id, speaker_order.get(speaker_id, idx))
            pali_text = line.get("paliRoman", "").strip()

            if clip_path.is_file() and clip_path.stat().st_size > 0 and not args.force:
                print(
                    f"  [{idx + 1:02d}/{len(transcript):02d}] Cached ({voice}): "
                    f"{pali_text[:52]}"
                )
                continue

            print(
                f"  [{idx + 1:02d}/{len(transcript):02d}] Synthesizing ({voice}): "
                f"{pali_text[:52]}"
            )
            synthesize_line_gemini(
                api_key=api_key,
                model=args.model,
                text=pali_text,
                voice_name=voice,
                level=level,
                dst_wav=clip_path,
                script=args.script,
            )
            if idx < len(transcript) - 1 and args.delay_sec > 0:
                time.sleep(args.delay_sec)

        print(f"--- Stitching {ep_id}.m4a with FFmpeg ---")
        build_episode(
            episode_id=ep_id,
            clips_dir=ep_clips_dir,
            output_dir=args.output_dir,
            manifest=args.manifest,
            update_manifest=args.update_manifest,
            r2_base_url=args.r2_base_url,
        )

    print(f"\nDone! Output .m4a files are in: {args.output_dir}")


if __name__ == "__main__":
    main()
