# Aether — CUDA Render Kernels

Local-only render pipeline. Not deployed to Railway — these run on the RTX 4090 in WSL2.

## Prerequisites (WSL2)

```bash
# Verify GPU is visible
nvidia-smi

# Install CUDA Toolkit 12.x (if not already)
wget https://developer.download.nvidia.com/compute/cuda/repos/ubuntu2204/x86_64/cuda-keyring_1.1-1_all.deb
sudo dpkg -i cuda-keyring_1.1-1_all.deb
sudo apt update && sudo apt install -y cuda-toolkit-12-6

# Build dependencies
sudo apt install -y cmake gcc g++ make
```

## Build

```bash
# Schwarzschild (Phase 1 — build first)
cd schwarzschild
mkdir build && cd build
cmake .. -DCMAKE_BUILD_TYPE=Release
make -j$(nproc)

# Kerr (Phase 2)
cd ../../kerr
mkdir build && cd build
cmake .. -DCMAKE_BUILD_TYPE=Release
make -j$(nproc)
```

## stb_image_write

Both kernels use [stb_image_write](https://github.com/nothings/stb) for PNG output.
Download `stb_image_write.h` into the kernel directory before building:

```bash
wget https://raw.githubusercontent.com/nothings/stb/master/stb_image_write.h
```

## Build Phases

| Phase | Kernel | CUDA Concepts |
|-------|--------|---------------|
| 1 | `schwarzschild/` | First kernel, thread indexing, memory layout, ODE per thread |
| 2 | `kerr/` | Constant memory, texture memory, RK4 integrator, divergence management |
| 3 | `kerr/` + coloring | Texture sampling, blackbody mapping, relativistic optics |
| 5 | `nebula/` (TBD) | 3D volume textures, participating media, ray marching |
| 6 | `quantum/` (TBD) | Complex arithmetic on GPU, wave function normalization |
| 7 | `stellar/` (TBD) | Fluid dynamics kernels, shock conditions |
