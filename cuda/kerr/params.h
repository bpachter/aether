#pragma once

// Physical and render parameters for the Kerr metric renderer.
// All quantities in geometric units: G = c = 1.
// Mass M is the unit of length. Set M = 1.

struct KerrParams {
    // Black hole
    float M;           // mass (geometric units — set to 1.0)
    float a;           // spin parameter (0 <= a <= M; 0 = Schwarzschild, M = extremal)

    // Observer
    float r_obs;       // observer radial coordinate (in units of M, e.g. 500.0)
    float theta_obs;   // observer polar angle (radians; pi/2 = equatorial)
    float phi_obs;     // observer azimuthal angle (radians)

    // Camera
    float fov;         // horizontal field of view (radians)
    int   width;       // image width in pixels
    int   height;      // image height in pixels

    // Integration
    int   max_steps;   // maximum RK4 steps per geodesic (e.g. 10000)
    float step_size;   // initial step size (adaptive; decreases near horizon)
    float r_horizon;   // event horizon radius = M + sqrt(M^2 - a^2)
    float r_disk_in;   // inner edge of accretion disk (ISCO radius)
    float r_disk_out;  // outer edge of accretion disk

    // Animation
    float frame_theta; // current observer inclination for this frame
};

// Compute event horizon from M and a.
// r+ = M + sqrt(M^2 - a^2)
inline float horizonRadius(float M, float a) {
    return M + sqrtf(M * M - a * a);
}

// ISCO (innermost stable circular orbit) radius for prograde equatorial orbit.
// Full expression from Bardeen, Press & Teukolsky (1972).
// For a = 0: r_isco = 6M (Schwarzschild ISCO)
// For a = M: r_isco = M  (extremal Kerr prograde ISCO)
inline float iscoRadius(float M, float a) {
    float z1 = 1.0f + cbrtf(1.0f - (a*a)/(M*M)) *
               (cbrtf(1.0f + a/M) + cbrtf(1.0f - a/M));
    float z2 = sqrtf(3.0f * (a*a)/(M*M) + z1 * z1);
    return M * (3.0f + z2 - sqrtf((3.0f - z1) * (3.0f + z1 + 2.0f * z2)));
}
