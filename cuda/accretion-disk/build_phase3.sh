#!/bin/bash
export PATH=/usr/local/cuda-12.6/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
cd /mnt/c/Users/benpa/OneDrive/Desktop/aether/cuda/accretion-disk/build
make -j$(nproc)
