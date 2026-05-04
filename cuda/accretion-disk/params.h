#pragma once
#include <math.h>

// Physical and render parameters — Kerr accretion disk renderer (Phase 3).
// Identical layout to kerr/params.h so ../kerr/geodesic.cu compiles unchanged.
// All quantities in geometric units: G = c = 1.  Mass M is the length unit.

struct KerrParams {
    float M;
    float a;

    float r_obs;
    float theta_obs;
    float phi_obs;

    float fov;
    int   width;
    int   height;

    int   max_steps;
    float step_size;

    float r_horizon;
    float r_disk_in;
    float r_disk_out;
    float disk_temp;

    float frame_theta;
};

inline float horizonRadius(float M, float a) {
    return M + sqrtf(fmaxf(0.0f, M*M - a*a));
}

inline float iscoRadius(float M, float a) {
    float am  = a / M;
    float z1  = 1.0f + cbrtf(1.0f - am*am) * (cbrtf(1.0f + am) + cbrtf(1.0f - am));
    float z2  = sqrtf(3.0f*am*am + z1*z1);
    return M * (3.0f + z2 - sqrtf((3.0f - z1)*(3.0f + z1 + 2.0f*z2)));
}
