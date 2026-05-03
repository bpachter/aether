#!/usr/bin/env bash
# Aether assembly pipeline — PNG sequence to WebM (VP9) and MP4 (H.264).
# Requires FFmpeg with VP9 and H.264 support.
#
# Usage:
#   ./pipeline/assemble.sh --exhibit kerr --frames /tmp/aether_frames_kerr --outdir web/public/renders

set -euo pipefail

EXHIBIT="kerr"
FRAME_DIR="/tmp/aether_frames_kerr"
OUTDIR="$(dirname "$0")/../web/public/renders"

while [[ $# -gt 0 ]]; do
    case $1 in
        --exhibit) EXHIBIT="$2"; shift 2 ;;
        --frames)  FRAME_DIR="$2"; shift 2 ;;
        --outdir)  OUTDIR="$2"; shift 2 ;;
        *)         shift ;;
    esac
done

WEBM_OUT="${OUTDIR}/${EXHIBIT}.webm"
MP4_OUT="${OUTDIR}/${EXHIBIT}.mp4"

mkdir -p "$OUTDIR"

echo "Assembling ${EXHIBIT}..."
echo "  Source : ${FRAME_DIR}/frame_%04d.png"
echo "  WebM   : ${WEBM_OUT}"
echo "  MP4    : ${MP4_OUT}"
echo ""

# WebM (VP9) — near-lossless, excellent compression for web
# -crf 18 = near-lossless quality (0 = lossless, 63 = worst)
# -b:v 0  = enable constant quality mode (required with VP9 CRF)
# -loop 0 = infinite loop in supporting players
ffmpeg -y \
    -framerate 30 \
    -i "${FRAME_DIR}/frame_%04d.png" \
    -c:v libvpx-vp9 \
    -crf 18 \
    -b:v 0 \
    -pix_fmt yuv420p \
    -an \
    "$WEBM_OUT"

# MP4 (H.264) — fallback for maximum compatibility
ffmpeg -y \
    -framerate 30 \
    -i "${FRAME_DIR}/frame_%04d.png" \
    -c:v libx264 \
    -crf 18 \
    -preset slow \
    -pix_fmt yuv420p \
    -movflags +faststart \
    -an \
    "$MP4_OUT"

echo ""
echo "Done."
echo "  $(du -sh "$WEBM_OUT" | cut -f1)  $WEBM_OUT"
echo "  $(du -sh "$MP4_OUT"  | cut -f1)  $MP4_OUT"
echo ""
echo "Commit these files and push to main to trigger Railway deploy."
