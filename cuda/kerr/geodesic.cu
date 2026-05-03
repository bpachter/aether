// Kerr geodesic integrator — RK4 ODE solver for null geodesics in Boyer-Lindquist coords.
//
// State vector: [t, r, theta, phi, pt, pr, ptheta, pphi] — 8 floats per photon.
// All 8 floats live in registers (fastest GPU memory, zero latency).
//
// References:
//   Bardeen, Press & Teukolsky (1972) — geodesics in Kerr spacetime
//   Luminet (1979) — original black hole image calculation
//   James et al. (2015) — Interstellar rendering (DNEG/Kip Thorne)

#include <cuda_runtime.h>
#include <math.h>
#include "params.h"

// ── Kerr geometry helpers ──────────────────────────────────────────────────

__device__ inline float sigma(float r, float theta, float a) {
    float cosT = cosf(theta);
    return r*r + a*a * cosT*cosT;
}

__device__ inline float delta(float r, float M, float a) {
    return r*r - 2.0f*M*r + a*a;
}

// ── Geodesic derivatives (right-hand side of Hamilton's equations) ─────────
//
// The Kerr metric in Boyer-Lindquist coordinates admits two conserved quantities
// per geodesic: energy E = -pt and axial angular momentum L = pphi.
// These allow dimensional reduction from 4D to 2D effective potential problem.
//
// We integrate the full 8-component state to allow generic (non-equatorial) orbits.

__device__ void geodesicDerivatives(
    const float4& pos,   // (t, r, theta, phi)
    const float4& mom,   // (pt, pr, ptheta, pphi)
    float4& dpos,        // output: d/dlambda of position
    float4& dmom,        // output: d/dlambda of momentum
    const KerrParams& p)
{
    float r     = pos.y;
    float theta = pos.z;
    float M     = p.M;
    float a     = p.a;

    float sinT  = sinf(theta);
    float cosT  = cosf(theta);
    float sin2T = sinT * sinT;

    float Sig   = sigma(r, theta, a);
    float Del   = delta(r, M, a);
    float rho2  = Sig;  // same quantity, alternate name from some refs

    // Position derivatives (contravariant 4-velocity from metric inverse)
    // Derived from Bardeen et al. (1972) equations 2.9 - 2.14
    float A    = (r*r + a*a)*(r*r + a*a) - Del * a*a * sin2T;
    float Sig2 = Sig * Sig;

    dpos.x = -(1.0f - 2.0f*M*r/Sig) * mom.x  // dt/dlambda
             - 2.0f*M*a*r*sin2T/Sig * mom.w;

    dpos.y = Del / Sig * mom.y;               // dr/dlambda

    dpos.z = 1.0f / Sig * mom.z;              // dtheta/dlambda

    dpos.w = -2.0f*M*a*r / (Sig * Del) * mom.x   // dphi/dlambda
             + (A / (Sig2 * Del)) * sin2T * mom.w
             - a*a*sin2T / (Sig * Del) * mom.x; // TODO: simplify with full Kerr inverse metric

    // Momentum derivatives (Christoffel symbols contracted with 4-momentum)
    // Placeholder structure — fill in full Christoffel computation.
    // See Rauch & Blandford (1994), Appendix A for the explicit expressions.
    float dSig_dr     =  2.0f * r;
    float dSig_dtheta = -2.0f * a*a * sinT * cosT;
    float dDel_dr     =  2.0f * r - 2.0f * M;

    dmom.x = 0.0f;  // pt conserved (energy)

    dmom.y = -0.5f / (Sig * Del) * (
        mom.y * mom.y * (Del * dSig_dr - Sig * dDel_dr)
        // + angular momentum terms (add during Phase 2 implementation)
    );

    dmom.z = -sinT * cosT / Sig * (
        -a*a * mom.y*mom.y  // simplified; expand during implementation
    );

    dmom.w = 0.0f;  // pphi conserved (angular momentum)
}

// ── 4th-order Runge-Kutta step ─────────────────────────────────────────────

__device__ void rk4Step(
    float4& pos,
    float4& mom,
    float h,
    const KerrParams& p)
{
    float4 k1p, k1m, k2p, k2m, k3p, k3m, k4p, k4m;

    // k1
    geodesicDerivatives(pos, mom, k1p, k1m, p);

    // k2
    float4 p2 = make_float4(pos.x + 0.5f*h*k1p.x, pos.y + 0.5f*h*k1p.y,
                             pos.z + 0.5f*h*k1p.z, pos.w + 0.5f*h*k1p.w);
    float4 m2 = make_float4(mom.x + 0.5f*h*k1m.x, mom.y + 0.5f*h*k1m.y,
                             mom.z + 0.5f*h*k1m.z, mom.w + 0.5f*h*k1m.w);
    geodesicDerivatives(p2, m2, k2p, k2m, p);

    // k3
    float4 p3 = make_float4(pos.x + 0.5f*h*k2p.x, pos.y + 0.5f*h*k2p.y,
                             pos.z + 0.5f*h*k2p.z, pos.w + 0.5f*h*k2p.w);
    float4 m3 = make_float4(mom.x + 0.5f*h*k2m.x, mom.y + 0.5f*h*k2m.y,
                             mom.z + 0.5f*h*k2m.z, mom.w + 0.5f*h*k2m.w);
    geodesicDerivatives(p3, m3, k3p, k3m, p);

    // k4
    float4 p4 = make_float4(pos.x + h*k3p.x, pos.y + h*k3p.y,
                             pos.z + h*k3p.z, pos.w + h*k3p.w);
    float4 m4 = make_float4(mom.x + h*k3m.x, mom.y + h*k3m.y,
                             mom.z + h*k3m.z, mom.w + h*k3m.w);
    geodesicDerivatives(p4, m4, k4p, k4m, p);

    // Combine
    pos.x += h/6.0f * (k1p.x + 2.0f*k2p.x + 2.0f*k3p.x + k4p.x);
    pos.y += h/6.0f * (k1p.y + 2.0f*k2p.y + 2.0f*k3p.y + k4p.y);
    pos.z += h/6.0f * (k1p.z + 2.0f*k2p.z + 2.0f*k3p.z + k4p.z);
    pos.w += h/6.0f * (k1p.w + 2.0f*k2p.w + 2.0f*k3p.w + k4p.w);

    mom.x += h/6.0f * (k1m.x + 2.0f*k2m.x + 2.0f*k3m.x + k4m.x);
    mom.y += h/6.0f * (k1m.y + 2.0f*k2m.y + 2.0f*k3m.y + k4m.y);
    mom.z += h/6.0f * (k1m.z + 2.0f*k2m.z + 2.0f*k3m.z + k4m.z);
    mom.w += h/6.0f * (k1m.w + 2.0f*k2m.w + 2.0f*k3m.w + k4m.w);
}

// ── Termination tests ──────────────────────────────────────────────────────

__device__ inline bool hitHorizon(const float4& pos, const KerrParams& p) {
    return pos.y <= p.r_horizon * 1.01f;
}

__device__ inline bool escaped(const float4& pos, const KerrParams& p) {
    return pos.y >= p.r_obs * 2.0f;
}

__device__ inline bool hitDisk(const float4& pos, const KerrParams& p) {
    float theta = pos.z;
    float r     = pos.y;
    // Disk is equatorial (theta ~ pi/2), between r_disk_in and r_disk_out
    float halfThick = 0.05f;  // half-thickness in radians
    return (fabsf(theta - (float)M_PI/2.0f) < halfThick)
        && (r >= p.r_disk_in)
        && (r <= p.r_disk_out);
}

// ── Photon initialization ──────────────────────────────────────────────────

__device__ void initPhoton(
    int px, int py,
    int width, int height,
    const KerrParams& p,
    float4& pos,
    float4& mom)
{
    // Map pixel to screen-plane angular offset
    float aspect = (float)width / (float)height;
    float dx = ((float)px / (float)(width  - 1) - 0.5f) * p.fov * aspect;
    float dy = ((float)py / (float)(height - 1) - 0.5f) * p.fov;

    // Place photon at observer, aimed at (dx, dy) offset from line of sight
    pos = make_float4(0.0f, p.r_obs, p.frame_theta + dy, p.phi_obs + dx);

    // Initial 4-momentum: primarily radial (inward), perturbed by screen offset
    // Null condition ds^2 = 0 normalized by camera frame metric
    // Simplified initialization — refine with proper camera frame transformation
    float pr0 = -1.0f;  // inward radial (sign convention: r decreasing toward BH)
    mom = make_float4(-1.0f, pr0, dy * p.r_obs, dx * p.r_obs * sinf(p.frame_theta));
}

// ── Main kernel ────────────────────────────────────────────────────────────

__global__ void renderKerr(float3* frameBuffer, KerrParams params) {
    int x = blockIdx.x * blockDim.x + threadIdx.x;
    int y = blockIdx.y * blockDim.y + threadIdx.y;
    if (x >= params.width || y >= params.height) return;

    float4 pos, mom;
    initPhoton(x, y, params.width, params.height, params, pos, mom);

    // Adaptive step: smaller near the horizon where curvature is extreme
    float h = params.step_size;

    for (int step = 0; step < params.max_steps; step++) {
        // Decrease step size when close to horizon
        float proximity = (pos.y - params.r_horizon) / params.r_horizon;
        h = params.step_size * fminf(1.0f, proximity * proximity + 0.01f);

        rk4Step(pos, mom, h, params);

        if (hitHorizon(pos, params)) {
            frameBuffer[y * params.width + x] = make_float3(0.0f, 0.0f, 0.0f);
            return;
        }
        if (hitDisk(pos, params)) {
            // diskColor defined in coloring.cu (via device function linkage)
            extern __device__ float3 diskColor(const float4& pos, const float4& mom, const KerrParams& p);
            frameBuffer[y * params.width + x] = diskColor(pos, mom, params);
            return;
        }
        if (escaped(pos, params)) {
            // starfield defined in coloring.cu
            extern __device__ float3 starfield(const float4& mom);
            frameBuffer[y * params.width + x] = starfield(mom);
            return;
        }
    }

    frameBuffer[y * params.width + x] = make_float3(0.0f, 0.0f, 0.0f);
}
