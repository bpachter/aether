#pragma once
#include <math.h>

// Schwarzschild renderer parameters.
// All quantities in geometric units: G = c = 1, mass M is the unit of length.

struct SchwarzschildParams {
    // Black hole
    float M;            // mass — set to 1.0 (everything measured in units of M)

    // Observer (static, at fixed r, theta, phi=0)
    float r_obs;        // radial distance from singularity (e.g. 50.0 M)
    float theta_obs;    // polar angle in radians (pi/2 = equatorial view)

    // Camera
    float fov;          // horizontal field of view in radians (e.g. 0.12)
    int   width;
    int   height;

    // Integration
    int   max_steps;    // maximum RK4 steps before giving up (e.g. 20000)
    float step_init;    // initial step size (e.g. 0.5)

    // Accretion disk (equatorial flat disk)
    float r_disk_in;    // inner edge = ISCO = 6M for Schwarzschild
    float r_disk_out;   // outer edge (e.g. 20.0 M)
    float disk_temp;    // peak disk temperature in Kelvin (e.g. 5e6)
};

// Event horizon radius for Schwarzschild: r_s = 2M
__host__ __device__ inline float horizonRadius(float M) {
    return 2.0f * M;
}

// ISCO (innermost stable circular orbit) for Schwarzschild: r_isco = 6M
__host__ __device__ inline float iscoRadius(float M) {
    return 6.0f * M;
}

// Critical impact parameter: photons with b < b_c fall into the horizon.
// b_c = 3*sqrt(3)*M ~ 5.196 M
__host__ __device__ inline float criticalImpactParam(float M) {
    return 3.0f * sqrtf(3.0f) * M;
}

// Schwarzschild redshift factor at radius r: f(r) = 1 - 2M/r
__host__ __device__ inline float lapse(float r, float M) {
    return 1.0f - 2.0f * M / r;
}
