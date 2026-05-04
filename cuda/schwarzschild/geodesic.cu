// Schwarzschild null geodesic integrator.
//
// State vector: [r, theta, p_r, p_theta] — 4 floats per photon, all in registers.
//
// Conserved quantities (constant throughout integration):
//   E = energy     = sqrt(f(r_obs))  [normalized to 1 in local frame]
//   L = z-angular-momentum = n_phi * r_obs * sin(theta_obs)
//
// Hamilton's equations (H = 0 for null geodesics):
//   dr/dlambda     = f(r) * p_r
//   dtheta/dlambda = p_theta / r^2
//   dp_r/dlambda   = -(M/r^2)*(E^2/f^2 + p_r^2) + p_theta^2/r^3 + L^2/(r^3*sin^2(theta))
//   dp_theta/dlambda = L^2 * cos(theta) / (r^2 * sin^3(theta))
//
// Reference: Misner, Thorne & Wheeler "Gravitation" §25.5 + §33.5

#include <cuda_runtime.h>
#include <math.h>
#include "params.h"

// ── Derivative evaluation ──────────────────────────────────────────────────

__device__ void schwarzschildDerivatives(
    float r, float theta, float pr, float ptheta,
    float E, float L, float M,
    float& dr, float& dtheta, float& dpr, float& dptheta)
{
    float f      = lapse(r, M);                // 1 - 2M/r
    float f2     = f * f;
    float r2     = r * r;
    float r3     = r2 * r;
    float sinT   = sinf(theta);
    float sin2T  = sinT * sinT;
    float cosT   = cosf(theta);

    // Protect against coordinate singularities at the poles (theta=0, pi)
    if (f < 1e-6f)    f     = 1e-6f;
    if (sin2T < 1e-6f) sin2T = 1e-6f;
    if (fabsf(sinT) < 1e-3f) sinT = copysignf(1e-3f, sinT);

    dr      = f * pr;
    dtheta  = ptheta / r2;
    dpr     = -(M / r2) * (E * E / f2 + pr * pr)
              + ptheta * ptheta / r3
              + L * L / (r3 * sin2T);
    dptheta = L * L * cosT / (r2 * sinT * sin2T);
}

// ── 4th-order Runge-Kutta step ─────────────────────────────────────────────

__device__ void rk4Step(
    float& r, float& theta, float& pr, float& ptheta,
    float E, float L, float M, float h)
{
    float k1r, k1t, k1pr, k1pt;
    float k2r, k2t, k2pr, k2pt;
    float k3r, k3t, k3pr, k3pt;
    float k4r, k4t, k4pr, k4pt;

    // k1 — derivative at current state
    schwarzschildDerivatives(r,                    theta,                    pr,                    ptheta,                    E, L, M, k1r, k1t, k1pr, k1pt);

    // k2 — derivative at midpoint using k1
    schwarzschildDerivatives(r + 0.5f*h*k1r,       theta + 0.5f*h*k1t,       pr + 0.5f*h*k1pr,       ptheta + 0.5f*h*k1pt,       E, L, M, k2r, k2t, k2pr, k2pt);

    // k3 — derivative at midpoint using k2
    schwarzschildDerivatives(r + 0.5f*h*k2r,       theta + 0.5f*h*k2t,       pr + 0.5f*h*k2pr,       ptheta + 0.5f*h*k2pt,       E, L, M, k3r, k3t, k3pr, k3pt);

    // k4 — derivative at endpoint using k3
    schwarzschildDerivatives(r + h*k3r,            theta + h*k3t,            pr + h*k3pr,            ptheta + h*k3pt,            E, L, M, k4r, k4t, k4pr, k4pt);

    // Weighted average (RK4 coefficients: 1/6, 2/6, 2/6, 1/6)
    float w = h / 6.0f;
    r      += w * (k1r  + 2.0f*k2r  + 2.0f*k3r  + k4r);
    theta  += w * (k1t  + 2.0f*k2t  + 2.0f*k3t  + k4t);
    pr     += w * (k1pr + 2.0f*k2pr + 2.0f*k3pr + k4pr);
    ptheta += w * (k1pt + 2.0f*k2pt + 2.0f*k3pt + k4pt);
}

// ── Termination conditions ─────────────────────────────────────────────────

__device__ bool hitHorizon(float r, float M) {
    return r <= 2.0f * M * 1.02f;  // 2% margin to avoid numerical issues at horizon
}

__device__ bool escaped(float r, float r_obs) {
    return r >= r_obs * 1.5f;
}

// Returns true if photon crossed the equatorial plane this step.
// Uses sign flip of cos(theta) to detect the crossing.
__device__ bool crossedDisk(float theta_prev, float theta_curr,
                                    float r, const SchwarzschildParams& p)
{
    float c_prev = cosf(theta_prev);
    float c_curr = cosf(theta_curr);
    bool  crossed = (c_prev * c_curr) < 0.0f;  // sign flip → crossed equator
    return crossed && (r >= p.r_disk_in) && (r <= p.r_disk_out);
}

// ── Camera → photon initial conditions ────────────────────────────────────
//
// Maps pixel (px, py) to an initial [r, theta, p_r, p_theta] state
// and returns conserved E and L.
//
// Tetrad (local orthonormal frame) at observer in Schwarzschild:
//   e_r̂ = sqrt(f) ∂_r   → p_r = n_r / sqrt(f)
//   e_θ̂ = (1/r) ∂_θ     → p_theta = n_theta * r
//   e_φ̂ = 1/(r sinθ) ∂_φ → L = n_phi * r * sin(theta)
// with E = sqrt(f(r_obs)) from the normalization condition.

__device__ void initPhoton(
    int px, int py,
    const SchwarzschildParams& p,
    float& r0, float& theta0, float& pr0, float& ptheta0,
    float& E, float& L)
{
    float aspect = (float)p.width / (float)p.height;

    // Angular offsets from image center (in radians of local sky angle)
    float dx = ((float)px / (float)(p.width  - 1) - 0.5f) * p.fov * aspect;
    float dy = ((float)py / (float)(p.height - 1) - 0.5f) * p.fov;

    // Local frame direction: center pixel → looking straight toward BH
    // dy > 0 = up in image = decreasing theta (toward north pole)
    float n_phi   =  dx;                           // rightward = +phi
    float n_theta = -dy;                           // upward = -theta
    float n_r     = -sqrtf(fmaxf(0.0f, 1.0f - dx*dx - dy*dy));  // inward (negative)

    // Convert to initial coordinate-basis state
    float f_obs = lapse(p.r_obs, p.M);
    float sqrtf_obs = sqrtf(f_obs);

    r0      = p.r_obs;
    theta0  = p.theta_obs;
    pr0     = n_r / sqrtf_obs;         // p_r from tetrad
    ptheta0 = n_theta * p.r_obs;       // p_theta from tetrad

    // Conserved quantities
    E = sqrtf_obs;                                        // normalized local energy
    L = n_phi * p.r_obs * sinf(p.theta_obs);             // axial angular momentum
}
