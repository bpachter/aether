#!/bin/bash
export PATH=/usr/local/cuda-12.6/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
mkdir -p /mnt/c/Users/benpa/OneDrive/Desktop/aether/cuda/accretion-disk/frames
cd /mnt/c/Users/benpa/OneDrive/Desktop/aether/cuda/accretion-disk/build
./accretion_render --animate --frames 240 --outdir ../frames
