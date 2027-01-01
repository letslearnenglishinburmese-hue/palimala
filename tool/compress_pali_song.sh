#!/usr/bin/env bash
# Compresses an AI-generated Pāḷi song (MP3/WAV) into a streaming-ready M4A
# (AAC 96 kbps, faststart) and prints durationMs, bytes, and sha256 for
# assets/pali_songs_manifest.json.
#
# Usage:
#   ./tool/compress_pali_song.sh input.mp3 suppabhatam_mitta

set -euo pipefail

if [ $# -lt 2 ]; then
  echo "Usage: $0 <input_audio_path> <song_id> [output_dir]" >&2
  exit 1
fi

INPUT="$1"
SONG_ID="$2"
OUT_DIR="${3:-$(dirname "$INPUT")}"
OUTPUT="${OUT_DIR}/${SONG_ID}.m4a"

ffmpeg -y -i "$INPUT" -vn -c:a aac -b:a 96k -movflags +faststart "$OUTPUT" -loglevel error

DURATION_SEC=$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "$OUTPUT")
DURATION_MS=$(python3 -c "print(round(float('$DURATION_SEC') * 1000))")
BYTES=$(stat -f%z "$OUTPUT" 2>/dev/null || stat -c%s "$OUTPUT")
SHA256=$(shasum -a 256 "$OUTPUT" | awk '{print $1}')

echo "Output:      $OUTPUT"
echo "durationMs:  $DURATION_MS"
echo "audioBytes:  $BYTES"
echo "audioSha256: $SHA256"
echo "R2 key:      ${SONG_ID}.m4a"
