#!/bin/bash
export PATH=/usr/local/cuda-12.6/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
FRAMES=/mnt/c/Users/benpa/OneDrive/Desktop/aether/cuda/accretion-disk/frames
OUT=/mnt/c/Users/benpa/OneDrive/Desktop/aether/web/public/renders

ffmpeg -y -framerate 30 -i "$FRAMES/frame_%04d.png" \
  -c:v libvpx-vp9 -b:v 0 -crf 28 -pix_fmt yuv420p \
  -loop 0 -an \
  "$OUT/accretion-disk.webm"

# Poster frame — mid-animation (frame 119 = θ at 74°)
cp "$FRAMES/frame_0119.png" "$OUT/accretion-disk.png"

echo "Done. Output: $OUT/accretion-disk.webm"
ls -lh "$OUT/accretion-disk.webm"
