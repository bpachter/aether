// Aether — Phase 2: Kerr Black Hole Renderer
//
// Geodesics in Kerr spacetime via Hamilton's equations.
// State: (r, θ, pr, pθ) + conserved E and L per photon.
// Each thread integrates one null geodesic (one pixel) independently.
//
// Build:
//   cd cuda/kerr && mkdir -p build && cd build
//   cmake .. -DCMAKE_BUILD_TYPE=Release && make -j$(nproc)
//
// Run (single frame, static image):
//   ./kerr_render
//
// Run (animation — 300 frames sweeping observer inclination):
//   ./kerr_render --animate --frames 300 --outdir ./frames

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <cuda_runtime.h>

#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "../schwarzschild/stb_image_write.h"

#include "params.h"

// Forward declarations — device functions defined in geodesic.cu and coloring.cu
__device__ void initPhoton(int px, int py, const KerrParams& p,
                           float& r0, float& theta0, float& pr0, float& ptheta0,
                           float& E, float& L);
__device__ void rk4Step(float& r, float& theta, float& pr, float& ptheta,
                        float E, float L, float M, float a, float h);
__device__ bool hitHorizon(float r, float r_horizon);
__device__ bool escaped(float r, float r_obs);
__device__ bool crossedDisk(float theta_prev, float theta_curr, float r, const KerrParams& p);
__device__ float3 diskColor(float r_hit, float E, float L, const KerrParams& p);
__device__ float3 starfield(int px, int py, float L, float E);

#define CUDA_CHECK(call) do { \
    cudaError_t _e = (call); \
    if (_e != cudaSuccess) { \
        fprintf(stderr, "CUDA error %s:%d — %s\n", __FILE__, __LINE__, cudaGetErrorString(_e)); \
        exit(EXIT_FAILURE); \
    } \
} while (0)

// ── The Kerr Kernel ────────────────────────────────────────────────────────
//
// One thread = one pixel = one photon.  Pure data parallelism, zero cross-thread
// communication.  The extra complexity vs. Schwarzschild is entirely in the
// geodesic equations; the CUDA structure is identical.

__global__ void renderKerr(float3* frameBuffer, KerrParams p) {
    int x = blockIdx.x * blockDim.x + threadIdx.x;
    int y = blockIdx.y * blockDim.y + threadIdx.y;
    if (x >= p.width || y >= p.height) return;

    float r, theta, pr, ptheta, E, L;
    initPhoton(x, y, p, r, theta, pr, ptheta, E, L);

    float theta_prev = theta;

    for (int step = 0; step < p.max_steps; step++) {
        // Adaptive step: shrink near the horizon where curvature diverges
        float proximity = (r - p.r_horizon) / (10.0f * p.M);
        float h = p.step_size * fminf(1.0f, proximity*proximity + 0.01f);
        h = fmaxf(h, 1e-5f);

        theta_prev = theta;
        rk4Step(r, theta, pr, ptheta, E, L, p.M, p.a, h);

        // Boyer-Lindquist θ ∈ [0, π] — reflect at poles
        if (theta < 0.0f)              { theta = -theta;                   ptheta = -ptheta; }
        if (theta > (float)M_PI)       { theta = 2.0f*(float)M_PI - theta; ptheta = -ptheta; }

        if (hitHorizon(r, p.r_horizon)) {
            frameBuffer[y * p.width + x] = make_float3(0.0f, 0.0f, 0.0f);
            return;
        }

        if (crossedDisk(theta_prev, theta, r, p)) {
            frameBuffer[y * p.width + x] = diskColor(r, E, L, p);
            return;
        }

        if (escaped(r, p.r_obs)) {
            frameBuffer[y * p.width + x] = starfield(x, y, L, E);
            return;
        }
    }

    // Photon trapped (photon sphere orbit) — absorbed
    frameBuffer[y * p.width + x] = make_float3(0.0f, 0.0f, 0.0f);
}

// ── PNG export with gamma correction ──────────────────────────────────────

static void writePNG(const char* path, const float3* buf, int width, int height) {
    unsigned char* img = (unsigned char*)malloc((size_t)width * height * 3);
    if (!img) { fprintf(stderr, "malloc failed\n"); return; }

    for (int i = 0; i < width * height; i++) {
        float r = powf(fminf(1.0f, fmaxf(0.0f, buf[i].x)), 1.0f / 2.2f);
        float g = powf(fminf(1.0f, fmaxf(0.0f, buf[i].y)), 1.0f / 2.2f);
        float b = powf(fminf(1.0f, fmaxf(0.0f, buf[i].z)), 1.0f / 2.2f);
        img[i*3 + 0] = (unsigned char)(r * 255.0f);
        img[i*3 + 1] = (unsigned char)(g * 255.0f);
        img[i*3 + 2] = (unsigned char)(b * 255.0f);
    }

    if (!stbi_write_png(path, width, height, 3, img, width * 3))
        fprintf(stderr, "Failed to write %s\n", path);
    free(img);
}

// ── Entry point ────────────────────────────────────────────────────────────

int main(int argc, char** argv) {
    KerrParams p = {};
    p.M         = 1.0f;
    p.a         = 0.9f;             // high spin — dramatic disk asymmetry
    p.r_obs     = 100.0f;
    p.theta_obs = 1.35f;            // ~77° — classic oblique-equatorial Kerr view
    p.phi_obs   = 0.0f;
    p.fov       = 0.14f;
    p.width     = 1920;
    p.height    = 1080;
    p.max_steps = 30000;
    p.step_size = 0.5f;
    p.r_horizon = horizonRadius(p.M, p.a);   // ≈ 1.436M for a=0.9
    p.r_disk_in = iscoRadius(p.M, p.a);      // ≈ 2.321M for a=0.9
    p.r_disk_out = 14.0f;
    p.disk_temp  = 6500.0f;         // 6500K at ISCO; Doppler modulates ~1300K–16000K
    p.frame_theta = p.theta_obs;

    const char* outDir = "./frames";
    int  nFrames = 1;
    bool animate = false;

    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--animate"))               animate  = true;
        if (!strcmp(argv[i], "--frames") && i+1 < argc)  nFrames  = atoi(argv[++i]);
        if (!strcmp(argv[i], "--outdir") && i+1 < argc)  outDir   = argv[++i];
        if (!strcmp(argv[i], "--spin")   && i+1 < argc) {
            p.a = atof(argv[++i]);
            p.r_horizon = horizonRadius(p.M, p.a);
            p.r_disk_in = iscoRadius(p.M, p.a);
        }
        if (!strcmp(argv[i], "--theta")  && i+1 < argc) {
            p.theta_obs = atof(argv[++i]);
            p.frame_theta = p.theta_obs;
        }
        if (!strcmp(argv[i], "--temp")   && i+1 < argc)  p.disk_temp = atof(argv[++i]);
        if (!strcmp(argv[i], "--width")  && i+1 < argc)  p.width     = atoi(argv[++i]);
        if (!strcmp(argv[i], "--height") && i+1 < argc)  p.height    = atoi(argv[++i]);
        if (!strcmp(argv[i], "--steps")  && i+1 < argc)  p.max_steps = atoi(argv[++i]);
    }

    if (!animate) nFrames = 1;

    printf("╔══════════════════════════════════════════╗\n");
    printf("║  Aether — Kerr Renderer  (Phase 2)        ║\n");
    printf("╚══════════════════════════════════════════╝\n\n");
    printf("  Resolution : %d × %d\n",  p.width, p.height);
    printf("  Spin  a/M  : %.3f\n",     p.a / p.M);
    printf("  Horizon r+ : %.4f M\n",   p.r_horizon);
    printf("  ISCO       : %.4f M\n",   p.r_disk_in);
    printf("  Observer   : r = %.1f M,  θ = %.3f rad (%.1f°)\n",
           p.r_obs, p.theta_obs, p.theta_obs * 180.0f / (float)M_PI);
    printf("  Disk temp  : %.0f K peak at ISCO\n", p.disk_temp);
    printf("  Frames     : %d\n\n", nFrames);

    size_t bufSize = (size_t)p.width * p.height * sizeof(float3);
    float3 *d_buf, *h_buf;
    CUDA_CHECK(cudaMalloc(&d_buf, bufSize));
    h_buf = (float3*)malloc(bufSize);

    dim3 blockDim(16, 16);
    dim3 gridDim(
        (p.width  + blockDim.x - 1) / blockDim.x,
        (p.height + blockDim.y - 1) / blockDim.y
    );

    long long totalThreads = (long long)gridDim.x * gridDim.y * blockDim.x * blockDim.y;
    printf("  Grid       : %d × %d blocks\n", gridDim.x, gridDim.y);
    printf("  Threads    : %lld (%d per block)\n\n", totalThreads, blockDim.x * blockDim.y);

    // Create output directory
    char mkCmd[600];
    snprintf(mkCmd, sizeof(mkCmd), "mkdir -p %s", outDir);
    system(mkCmd);

    cudaEvent_t t0, t1;
    CUDA_CHECK(cudaEventCreate(&t0));
    CUDA_CHECK(cudaEventCreate(&t1));

    for (int f = 0; f < nFrames; f++) {
        if (animate) {
            // Sweep θ: 80° (near-equatorial) → 15° (near-polar) → 80°
            float t = (float)f / (float)(nFrames - 1);
            float deg = (t < 0.5f)
                ? 80.0f - t * 2.0f * 65.0f          // 80° → 15°
                : 15.0f + (t - 0.5f) * 2.0f * 65.0f; // 15° → 80°
            p.frame_theta = deg * (float)M_PI / 180.0f;
        }

        printf("  Rendering frame %d/%d  (θ = %.1f°) ...\n",
               f+1, nFrames, p.frame_theta * 180.0f / (float)M_PI);

        CUDA_CHECK(cudaEventRecord(t0));
        renderKerr<<<gridDim, blockDim>>>(d_buf, p);
        CUDA_CHECK(cudaGetLastError());
        CUDA_CHECK(cudaDeviceSynchronize());
        CUDA_CHECK(cudaEventRecord(t1));
        CUDA_CHECK(cudaEventSynchronize(t1));

        float ms = 0.0f;
        CUDA_CHECK(cudaEventElapsedTime(&ms, t0, t1));
        printf("  Done in %.1f ms\n", ms);

        CUDA_CHECK(cudaMemcpy(h_buf, d_buf, bufSize, cudaMemcpyDeviceToHost));

        char outPath[512];
        if (animate)
            snprintf(outPath, sizeof(outPath), "%s/frame_%04d.png", outDir, f);
        else
            snprintf(outPath, sizeof(outPath), "%s/frame_0000.png", outDir);

        writePNG(outPath, h_buf, p.width, p.height);
        printf("  Saved → %s\n\n", outPath);
    }

    free(h_buf);
    CUDA_CHECK(cudaFree(d_buf));
    CUDA_CHECK(cudaEventDestroy(t0));
    CUDA_CHECK(cudaEventDestroy(t1));

    return 0;
}
