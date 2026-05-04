// Aether — Phase 1: Schwarzschild Black Hole Renderer
//
// This is the first CUDA kernel in the Aether project.
// It teaches every foundational concept before Kerr adds complexity:
//
//   ① Thread indexing    — mapping (blockIdx, threadIdx) to pixel (x, y)
//   ② Register memory   — photon state [r, θ, p_r, p_θ] stays in registers
//   ③ ODE per thread    — each thread integrates one complete geodesic
//   ④ Early exit        — return as soon as photon fate is determined
//   ⑤ Memory coalescing — frameBuffer writes are row-major, adjacent threads
//                          write adjacent memory addresses
//
// Build: see build.sh
// Run:   ./build/schwarzschild_render
// Output: frames/frame_0000.png

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <cuda_runtime.h>

#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "stb_image_write.h"

#include "params.h"

// Forward declarations — defined in geodesic.cu and coloring.cu
__device__ void initPhoton(int px, int py, const SchwarzschildParams& p,
                            float& r, float& theta, float& pr, float& ptheta,
                            float& E, float& L);
__device__ void rk4Step(float& r, float& theta, float& pr, float& ptheta,
                         float E, float L, float M, float h);
__device__ bool hitHorizon(float r, float M);
__device__ bool escaped(float r, float r_obs);
__device__ bool crossedDisk(float theta_prev, float theta_curr, float r,
                             const SchwarzschildParams& p);
__device__ float3 diskColor(float r_hit, const SchwarzschildParams& p);
__device__ float3 starfield(int px, int py, float L, float E);

#define CUDA_CHECK(call) do { \
    cudaError_t err = (call); \
    if (err != cudaSuccess) { \
        fprintf(stderr, "CUDA error at %s:%d: %s\n", __FILE__, __LINE__, cudaGetErrorString(err)); \
        exit(EXIT_FAILURE); \
    } \
} while (0)

// ── The Kernel ────────────────────────────────────────────────────────────
//
// Each thread owns exactly one pixel. One photon. One complete geodesic.
// No communication between threads. No shared state. Pure parallelism.

__global__ void renderSchwarzschild(float3* frameBuffer, SchwarzschildParams p) {

    // ① Thread indexing: which pixel does this thread own?
    int x = blockIdx.x * blockDim.x + threadIdx.x;
    int y = blockIdx.y * blockDim.y + threadIdx.y;
    if (x >= p.width || y >= p.height) return;  // guard against edge blocks

    // ② Register memory: photon state — fastest possible, zero latency
    //    All 4 state variables + 2 conserved quantities live here.
    float r, theta, pr, ptheta, E, L;
    initPhoton(x, y, p, r, theta, pr, ptheta, E, L);

    // ③ ODE per thread: integrate this photon's geodesic until fate determined
    float theta_prev = theta;

    for (int step = 0; step < p.max_steps; step++) {

        // Adaptive step size: reduce near the horizon where curvature is extreme.
        // Far from the hole: full step. Within 10M: shrink proportionally.
        float proximity = (r - horizonRadius(p.M)) / (10.0f * p.M);
        float h = p.step_init * fminf(1.0f, proximity * proximity + 0.01f);
        h = fmaxf(h, 1e-4f);  // floor: never less than 1e-4

        // Keep theta_prev for disk crossing detection
        theta_prev = theta;

        rk4Step(r, theta, pr, ptheta, E, L, p.M, h);

        // Reflect theta at the poles — Boyer-Lindquist coords cover [0, pi].
        // A photon crossing theta=0 or theta=pi reflects back (spherical symmetry).
        if (theta < 0.0f)            { theta = -theta;           ptheta = -ptheta; }
        if (theta > (float)M_PI)     { theta = 2.0f*(float)M_PI - theta; ptheta = -ptheta; }

        // ④ Early exit: check fate after each step

        // Photon swallowed by the event horizon → black
        if (hitHorizon(r, p.M)) {
            frameBuffer[y * p.width + x] = make_float3(0.0f, 0.0f, 0.0f);
            return;
        }

        // Photon crossed the accretion disk → glowing disk emission
        if (crossedDisk(theta_prev, theta, r, p)) {
            frameBuffer[y * p.width + x] = diskColor(r, p);
            return;
        }

        // Photon escaped to infinity → background starfield (gravitationally lensed)
        if (escaped(r, p.r_obs)) {
            frameBuffer[y * p.width + x] = starfield(x, y, L, E);
            return;
        }
    }

    // Photon stuck (orbiting photon sphere) — treat as absorbed
    frameBuffer[y * p.width + x] = make_float3(0.0f, 0.0f, 0.0f);
}

// ── PNG export ─────────────────────────────────────────────────────────────

static void writePNG(const char* path, const float3* buf, int width, int height) {
    unsigned char* img = (unsigned char*)malloc((size_t)width * height * 3);
    if (!img) { fprintf(stderr, "malloc failed\n"); return; }

    for (int i = 0; i < width * height; i++) {
        // Tone mapping: simple exposure adjustment then gamma correction
        float r = fminf(1.0f, buf[i].x);
        float g = fminf(1.0f, buf[i].y);
        float b = fminf(1.0f, buf[i].z);

        // Gamma 2.2 (sRGB approximation)
        r = powf(r, 1.0f / 2.2f);
        g = powf(g, 1.0f / 2.2f);
        b = powf(b, 1.0f / 2.2f);

        img[i*3 + 0] = (unsigned char)(r * 255.0f);
        img[i*3 + 1] = (unsigned char)(g * 255.0f);
        img[i*3 + 2] = (unsigned char)(b * 255.0f);
    }

    if (!stbi_write_png(path, width, height, 3, img, width * 3)) {
        fprintf(stderr, "Failed to write %s\n", path);
    }
    free(img);
}

// ── Entry point ────────────────────────────────────────────────────────────

int main(int argc, char** argv) {
    // Default render parameters
    SchwarzschildParams p = {};
    p.M          = 1.0f;
    p.r_obs      = 100.0f;         // observer at 100M — full shadow fits in frame
    p.theta_obs  = 1.05f;          // 60° — classic 3/4 view of disk + shadow
    p.fov        = 0.14f;          // radians — shadow diameter ≈ 0.10 rad, fits with margin
    p.width      = 1920;
    p.height     = 1080;
    p.max_steps  = 20000;
    p.step_init  = 0.5f;
    p.r_disk_in  = iscoRadius(p.M);    // 6M
    p.r_disk_out = 26.0f;
    p.disk_temp  = 9000.0f;            // 9000K — visual range: orange outer → blue-white inner

    const char* outDir = "./frames";

    // Parse command-line overrides
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--width")  && i+1 < argc) p.width      = atoi(argv[++i]);
        if (!strcmp(argv[i], "--height") && i+1 < argc) p.height     = atoi(argv[++i]);
        if (!strcmp(argv[i], "--fov")    && i+1 < argc) p.fov        = atof(argv[++i]);
        if (!strcmp(argv[i], "--theta")  && i+1 < argc) p.theta_obs  = atof(argv[++i]);
        if (!strcmp(argv[i], "--robs")   && i+1 < argc) p.r_obs      = atof(argv[++i]);
        if (!strcmp(argv[i], "--temp")   && i+1 < argc) p.disk_temp  = atof(argv[++i]);
        if (!strcmp(argv[i], "--outdir") && i+1 < argc) outDir       = argv[++i];
        if (!strcmp(argv[i], "--steps")  && i+1 < argc) p.max_steps  = atoi(argv[++i]);
    }

    // Print configuration
    printf("╔══════════════════════════════════════════╗\n");
    printf("║  Aether — Schwarzschild Renderer          ║\n");
    printf("╚══════════════════════════════════════════╝\n\n");
    printf("  Resolution : %d × %d\n",  p.width, p.height);
    printf("  Observer   : r = %.1f M,  θ = %.3f rad (%.1f°)\n",
           p.r_obs, p.theta_obs, p.theta_obs * 180.0f / M_PI);
    printf("  Horizon    : r = %.1f M\n", horizonRadius(p.M));
    printf("  ISCO       : r = %.1f M\n", iscoRadius(p.M));
    printf("  Disk temp  : %.2e K (peak at ISCO)\n", p.disk_temp);
    printf("  b_critical : %.4f M  (shadow boundary)\n", criticalImpactParam(p.M));

    // ⑤ Memory coalescing: layout = [row0_px0, row0_px1, ..., row1_px0, ...]
    //    Adjacent threads (same row) write adjacent float3 addresses.
    size_t bufSize = (size_t)p.width * p.height * sizeof(float3);

    float3* d_buf;
    CUDA_CHECK(cudaMalloc(&d_buf, bufSize));

    // Block size: 16×16 = 256 threads per block.
    // RTX 4090 max occupancy for a divergent kernel (see Grand Strategy §4.8).
    dim3 blockDim(16, 16);
    dim3 gridDim(
        (p.width  + blockDim.x - 1) / blockDim.x,
        (p.height + blockDim.y - 1) / blockDim.y
    );

    long long totalThreads = (long long)gridDim.x * gridDim.y * blockDim.x * blockDim.y;
    printf("\n  Grid       : %d × %d blocks\n", gridDim.x, gridDim.y);
    printf("  Threads    : %lld total (%d per block)\n\n", totalThreads, blockDim.x * blockDim.y);
    printf("  Rendering...\n");

    // GPU timer
    cudaEvent_t t0, t1;
    CUDA_CHECK(cudaEventCreate(&t0));
    CUDA_CHECK(cudaEventCreate(&t1));
    CUDA_CHECK(cudaEventRecord(t0));

    renderSchwarzschild<<<gridDim, blockDim>>>(d_buf, p);
    CUDA_CHECK(cudaGetLastError());
    CUDA_CHECK(cudaDeviceSynchronize());

    CUDA_CHECK(cudaEventRecord(t1));
    CUDA_CHECK(cudaEventSynchronize(t1));

    float ms = 0.0f;
    CUDA_CHECK(cudaEventElapsedTime(&ms, t0, t1));
    printf("  Done in %.1f ms (%.2f seconds)\n\n", ms, ms / 1000.0f);

    // Copy result back to host
    float3* h_buf = (float3*)malloc(bufSize);
    CUDA_CHECK(cudaMemcpy(h_buf, d_buf, bufSize, cudaMemcpyDeviceToHost));

    // Write PNG
    char outPath[512];
    snprintf(outPath, sizeof(outPath), "%s/frame_0000.png", outDir);

    // Create output directory (ignore if exists)
    char mkdirCmd[600];
    snprintf(mkdirCmd, sizeof(mkdirCmd), "mkdir -p %s", outDir);
    system(mkdirCmd);

    writePNG(outPath, h_buf, p.width, p.height);
    printf("  Saved → %s\n", outPath);

    // Cleanup
    free(h_buf);
    CUDA_CHECK(cudaFree(d_buf));
    CUDA_CHECK(cudaEventDestroy(t0));
    CUDA_CHECK(cudaEventDestroy(t1));

    return 0;
}
