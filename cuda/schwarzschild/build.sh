#!/usr/bin/env bash
# Build and run the Schwarzschild renderer.
# Run from the cuda/schwarzschild/ directory inside WSL2.
#
# Usage: ./build.sh [--run] [--width W] [--height H] [--theta T]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

RUN=false
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
    case $1 in
        --run)    RUN=true; shift ;;
        *)        EXTRA_ARGS+=("$1"); shift ;;
    esac
done

# Download stb_image_write.h if not present
if [[ ! -f stb_image_write.h ]]; then
    echo "Downloading stb_image_write.h..."
    curl -sSL "https://raw.githubusercontent.com/nothings/stb/master/stb_image_write.h" \
         -o stb_image_write.h
    echo "Done."
fi

# Build
echo "Building Schwarzschild renderer (RTX 4090, CC 8.9)..."
mkdir -p build
cd build

cmake .. \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CUDA_COMPILER=/usr/local/cuda-12.6/bin/nvcc \
    -DCMAKE_CUDA_ARCHITECTURES=89 \
    -Wno-dev \
    2>&1 | grep -v "^--"

make -j"$(nproc)" 2>&1

cd ..

echo ""
echo "Build complete: $(ls -lh build/schwarzschild_render | awk '{print $5, $9}')"
echo ""

if $RUN || [[ ${#EXTRA_ARGS[@]} -gt 0 ]]; then
    OUTDIR="../../web/public/renders"
    mkdir -p "$OUTDIR"
    mkdir -p frames

    echo "Launching render..."
    ./build/schwarzschild_render --outdir frames "${EXTRA_ARGS[@]}"

    # Copy result to web app
    if [[ -f frames/frame_0000.png ]]; then
        cp frames/frame_0000.png "$OUTDIR/schwarzschild.png"
        echo "Copied to $OUTDIR/schwarzschild.png"
    fi
fi
