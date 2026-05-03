#!/usr/bin/env bash
# Aether render pipeline — launches CUDA binary and manages frame output.
# Run from WSL2 on the machine with the RTX 4090.
#
# Usage:
#   ./pipeline/render.sh [--exhibit kerr|schwarzschild] [--frames N] [--spin 0.9]

set -euo pipefail

EXHIBIT="${1:-kerr}"
FRAMES=300
SPIN=0.9
OUTDIR="$(dirname "$0")/../web/public/renders"

# Parse args
while [[ $# -gt 0 ]]; do
    case $1 in
        --exhibit) EXHIBIT="$2"; shift 2 ;;
        --frames)  FRAMES="$2";  shift 2 ;;
        --spin)    SPIN="$2";    shift 2 ;;
        *)         shift ;;
    esac
done

BINARY="$(dirname "$0")/../cuda/${EXHIBIT}/build/${EXHIBIT}_render"
FRAME_DIR="/tmp/aether_frames_${EXHIBIT}"

if [[ ! -f "$BINARY" ]]; then
    echo "Error: binary not found at $BINARY"
    echo "Build it first: cd cuda/${EXHIBIT} && mkdir build && cd build && cmake .. && make"
    exit 1
fi

mkdir -p "$FRAME_DIR"
mkdir -p "$OUTDIR"

echo "Aether Render Pipeline"
echo "  Exhibit : ${EXHIBIT}"
echo "  Frames  : ${FRAMES}"
echo "  Output  : ${FRAME_DIR}"
echo ""

"$BINARY" --animate --frames "$FRAMES" --outdir "$FRAME_DIR" --spin "$SPIN"

echo ""
echo "Render complete. Assembling animation..."

"$(dirname "$0")/assemble.sh" --exhibit "$EXHIBIT" --frames "$FRAME_DIR" --outdir "$OUTDIR"
