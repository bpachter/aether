#pragma once
#include <math.h>

// Physical and render parameters for the Kerr metric renderer.
// All quantities in geometric units: G = c = 1.  Mass M is the length unit.
//
// Kerr geometry:
//   Σ = r² + a²cos²θ
//   Δ = r² - 2Mr + a²
//   A = (r²+a²)² - Δa²sin²θ
//   N = Δ - a²sin²θ  (= r²-2Mr+a²cos²θ)
//
// Inverse metric components (Boyer-Lindquist):
//   g^tt  = -A/(ΣΔ)     g^tφ  = -2Mar/(ΣΔ)
//   g^rr  = Δ/Σ         g^θθ  = 1/Σ        g^φφ  = N/(ΣΔsin²θ)

struct KerrParams {
    float M;           // mass (set to 1.0 — all lengths in units of M)
    float a;           // spin parameter  0 ≤ a ≤ M  (0 = Schwarzschild, M = extremal)

    float r_obs;       // observer radial coordinate (e.g. 100M)
    float theta_obs;   // observer inclination from north pole (radians, π/2 = equatorial)
    float phi_obs;     // observer azimuth (radians, usually 0)

    float fov;         // horizontal field of view (radians)
    int   width;
    int   height;

    int   max_steps;   // max RK4 steps per geodesic
    float step_size;   // initial step size (adaptive reduction near horizon)

    float r_horizon;   // outer horizon radius = M + √(M²-a²)
    float r_disk_in;   // inner disk edge (ISCO radius for prograde orbit)
    float r_disk_out;  // outer disk edge
    float disk_temp;   // peak disk temperature at ISCO (Kelvin)

    float frame_theta; // current observer inclination for animation frame
};

// Outer event horizon: r+ = M + √(M² - a²)
inline float horizonRadius(float M, float a) {
    return M + sqrtf(fmaxf(0.0f, M*M - a*a));
}

// Prograde ISCO radius — Bardeen, Press & Teukolsky (1972) eq. 2.21.
//   a = 0 → r_isco = 6M  (Schwarzschild)
//   a = M → r_isco = M   (extremal Kerr prograde)
inline float iscoRadius(float M, float a) {
    float am  = a / M;
    float z1  = 1.0f + cbrtf(1.0f - am*am) * (cbrtf(1.0f + am) + cbrtf(1.0f - am));
    float z2  = sqrtf(3.0f*am*am + z1*z1);
    return M * (3.0f + z2 - sqrtf((3.0f - z1)*(3.0f + z1 + 2.0f*z2)));
}
