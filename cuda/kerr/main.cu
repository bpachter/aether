// Aether — Kerr Black Hole Renderer
// Entry point: kernel launch, frame loop, PNG export.
//
// Build:
//   mkdir build && cd build
//   cmake .. -DCMAKE_BUILD_TYPE=Release
//   make -j$(nproc)
//
// Run (single frame):
//   ./kerr_render --output ../../../web/public/renders/kerr_0000.png
//
// Run (animation):
//   ../../../pipeline/render.sh

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <cuda_runtime.h>

#define STB_IMAGE_WRITE_IMPLEMENTATION
#include "stb_image_write.h"

#include "params.h"

// Forward declarations of device functions (defined in geodesic.cu and coloring.cu)
__global__ void renderKerr(float3* frameBuffer, KerrParams params);

#define CUDA_CHECK(call) do { \
    cudaError_t err = (call); \
    if (err != cudaSuccess) { \
        fprintf(stderr, "CUDA error at %s:%d — %s\n", __FILE__, __LINE__, cudaGetErrorString(err)); \
        exit(EXIT_FAILURE); \
    } \
} while (0)

static void writeFrame(const char* path, float3* h_buf, int width, int height) {
    unsigned char* img = (unsigned char*)malloc(width * height * 3);
    for (int i = 0; i < width * height; i++) {
        img[i*3 + 0] = (unsigned char)fminf(h_buf[i].x * 255.0f, 255.0f);
        img[i*3 + 1] = (unsigned char)fminf(h_buf[i].y * 255.0f, 255.0f);
        img[i*3 + 2] = (unsigned char)fminf(h_buf[i].z * 255.0f, 255.0f);
    }
    stbi_write_png(path, width, height, 3, img, width * 3);
    free(img);
}

int main(int argc, char** argv) {
    // Default parameters — single frame, equatorial view
    KerrParams params = {};
    params.M          = 1.0f;
    params.a          = 0.9f;           // highly spinning (0 = Schwarzschild, 1 = extremal)
    params.r_obs      = 500.0f;
    params.theta_obs  = (float)M_PI / 2.0f;  // equatorial plane
    params.phi_obs    = 0.0f;
    params.fov        = 0.08f;          // radians — tight FOV to fill frame with the hole
    params.width      = 1920;
    params.height     = 1080;
    params.max_steps  = 10000;
    params.step_size  = 0.5f;
    params.r_horizon  = horizonRadius(params.M, params.a);
    params.r_disk_in  = iscoRadius(params.M, params.a);
    params.r_disk_out = 20.0f;
    params.frame_theta = params.theta_obs;

    const char* outDir = "./frames";
    int nFrames = 1;
    bool animate = false;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--animate") == 0)  animate = true;
        if (strcmp(argv[i], "--frames") == 0 && i+1 < argc) nFrames = atoi(argv[++i]);
        if (strcmp(argv[i], "--outdir") == 0 && i+1 < argc) outDir = argv[++i];
        if (strcmp(argv[i], "--spin") == 0 && i+1 < argc) {
            params.a = atof(argv[++i]);
            params.r_horizon = horizonRadius(params.M, params.a);
            params.r_disk_in = iscoRadius(params.M, params.a);
        }
    }

    if (!animate) nFrames = 1;

    size_t bufSize = params.width * params.height * sizeof(float3);
    float3* d_buf;
    CUDA_CHECK(cudaMalloc(&d_buf, bufSize));

    float3* h_buf = (float3*)malloc(bufSize);

    dim3 blockDim(16, 16);
    dim3 gridDim(
        (params.width  + blockDim.x - 1) / blockDim.x,
        (params.height + blockDim.y - 1) / blockDim.y
    );

    printf("Aether — Kerr Renderer\n");
    printf("  Resolution : %d x %d\n", params.width, params.height);
    printf("  Spin (a/M) : %.3f\n", params.a / params.M);
    printf("  r_horizon  : %.4f M\n", params.r_horizon);
    printf("  r_isco     : %.4f M\n", params.r_disk_in);
    printf("  Grid       : %d x %d blocks x %d threads\n",
           gridDim.x, gridDim.y, blockDim.x * blockDim.y);
    printf("  Frames     : %d\n\n", nFrames);

    for (int f = 0; f < nFrames; f++) {
        if (animate) {
            // Sweep observer inclination from 80° (near-equatorial) to 20° (near-polar) and back
            float t = (float)f / (float)(nFrames - 1);
            float angle = (t < 0.5f)
                ? 80.0f - t * 2.0f * 60.0f        // 80° → 20°
                : 20.0f + (t - 0.5f) * 2.0f * 60.0f; // 20° → 80°
            params.frame_theta = angle * (float)M_PI / 180.0f;
        }

        renderKerr<<<gridDim, blockDim>>>(d_buf, params);
        CUDA_CHECK(cudaGetLastError());
        CUDA_CHECK(cudaDeviceSynchronize());

        CUDA_CHECK(cudaMemcpy(h_buf, d_buf, bufSize, cudaMemcpyDeviceToHost));

        char path[512];
        snprintf(path, sizeof(path), "%s/frame_%04d.png", outDir, f);
        writeFrame(path, h_buf, params.width, params.height);

        printf("\r  Frame %d/%d", f + 1, nFrames);
        fflush(stdout);
    }

    printf("\nDone.\n");

    free(h_buf);
    CUDA_CHECK(cudaFree(d_buf));
    return 0;
}
