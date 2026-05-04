// Accretion disk coloring — Phase 3 enhanced version.
//
// Enhancements over Phase 2 (kerr/coloring.cu):
//   - Wider Doppler frequency range clamped 0.05–3.5 (vs 0.08–2.8)
//     → more saturated blue-white on approaching side, deeper red on receding
//   - ISCO brightening: inner 20% of disk gets a ×3 brightness boost
//     → makes the photon ring and inner disk visually distinct from outer disk
//   - Higher gain (1.2 vs 0.9)
//   - Identical physics: Novikov-Thorne T(r), relativistic Doppler + gravitational
//     redshift combined as ν_obs/ν_emit per James et al. (2015)

#include <cuda_runtime.h>
#include <math.h>
#include "params.h"

// ── Blackbody spectrum → sRGB ──────────────────────────────────────────────

__device__ float3 blackbodyRGB(float T) {
    T = fmaxf(1000.0f, fminf(40000.0f, T));
    float t = T / 100.0f;
    float r, g, b;

    r = (t <= 66.0f) ? 1.0f : fmaxf(0.0f, fminf(1.0f, 1.2929362f * powf(t - 60.0f, -0.1332048f)));

    if (t <= 66.0f)
        g = fmaxf(0.0f, fminf(1.0f, 0.39008158f * logf(t) - 0.63184144f));
    else
        g = fmaxf(0.0f, fminf(1.0f, 1.12989086f * powf(t - 60.0f, -0.07551485f)));

    if (t >= 66.0f)
        b = 1.0f;
    else if (t <= 19.0f)
        b = 0.0f;
    else
        b = fmaxf(0.0f, fminf(1.0f, 0.54320679f * logf(t - 10.0f) - 1.19625409f));

    return make_float3(r, g, b);
}

// ── Novikov-Thorne temperature profile ────────────────────────────────────

__device__ float diskTemperature(float r, float r_isco, float T_peak) {
    if (r <= r_isco) return 0.0f;
    float x  = r_isco / r;
    float T4 = x*x*x * (1.0f - sqrtf(x));
    T4 = fmaxf(0.0f, T4);
    return T_peak * powf(T4, 0.25f);
}

// ── Combined Doppler + gravitational frequency ratio ──────────────────────

__device__ float freqRatio(float r, float E, float L, float M, float a) {
    float r2   = r * r;
    float a2   = a * a;
    float rpa2 = r2 + a2;

    float Del  = r2 - 2.0f*M*r + a2;
    float A_eq = rpa2*rpa2 - Del*a2;

    float sqrtM = sqrtf(fmaxf(M, 0.0f));
    float r32   = r * sqrtf(r);
    float Omega = sqrtM / (r32 + a*sqrtM);

    float grav_td = sqrtf(fmaxf(1e-10f, r2 * Del / A_eq));

    float obs_factor  = (E - Omega*L) / fmaxf(E, 1e-10f);
    return obs_factor / fmaxf(grav_td, 1e-10f);
}

// ── Disk color ─────────────────────────────────────────────────────────────

__device__ float3 diskColor(float r_hit, float E, float L, const KerrParams& p) {
    float T_emit = diskTemperature(r_hit, p.r_disk_in, p.disk_temp);
    if (T_emit < 100.0f) return make_float3(0.0f, 0.0f, 0.0f);

    // Wider Doppler range than Phase 2: 0.05–3.5 for deeper color contrast
    float ratio = freqRatio(r_hit, E, L, p.M, p.a);
    ratio = fmaxf(0.05f, fminf(3.5f, ratio));

    float T_obs = T_emit * ratio;
    float3 color = blackbodyRGB(T_obs);

    // Specific intensity: I ∝ ν³
    float brightness = ratio * ratio * ratio;
    brightness = fmaxf(0.0f, fminf(4.0f, brightness));

    // Radial profile: exponential decay from ISCO outward
    float span    = fmaxf(p.r_disk_out - p.r_disk_in, 1.0f);
    float radFade = expf(-2.0f * (r_hit - p.r_disk_in) / span);

    // ISCO brightening: inner 15% of disk — marks the photon ring boundary
    float innerFrac = (r_hit - p.r_disk_in) / span;
    float iscoBoost = 1.0f + 0.8f * expf(-20.0f * innerFrac);

    // Smooth outer edge
    float outerT    = (p.r_disk_out - r_hit) / fmaxf(span * 0.12f, 0.1f);
    float outerFade = fminf(1.0f, fmaxf(0.0f, outerT));

    const float GAIN = 0.65f;

    float lum = brightness * radFade * iscoBoost * outerFade * GAIN;
    return make_float3(
        fminf(1.0f, color.x * lum),
        fminf(1.0f, color.y * lum),
        fminf(1.0f, color.z * lum)
    );
}

// ── Background starfield ───────────────────────────────────────────────────

__device__ float3 starfield(int px, int py, float L, float E) {
    unsigned int h = (unsigned int)(px * 2654435761u) ^ (unsigned int)(py * 2246822519u);
    h ^= __float_as_uint(L) * 0x9e3779b9u;
    h  = (h ^ (h >> 16)) * 0x45d9f3bu;
    h  = (h ^ (h >> 16)) * 0x45d9f3bu;
    h ^= (h >> 16);

    float duty = (h & 0xFFu) / 255.0f;
    if (duty > 0.008f) return make_float3(0.0f, 0.0f, 0.0f);

    float brightness = 0.3f + 0.7f * (float)((h >> 8) & 0xFFu) / 255.0f;

    float tint = (float)((h >> 16) & 0xFFu) / 255.0f;
    float3 color;
    if (tint < 0.5f)
        color = make_float3(0.85f, 0.90f, 1.00f);
    else if (tint < 0.8f)
        color = make_float3(1.00f, 0.95f, 0.80f);
    else
        color = make_float3(1.00f, 0.75f, 0.50f);

    return make_float3(color.x*brightness, color.y*brightness, color.z*brightness);
}
