// Kerr disk coloring — Doppler shift + gravitational redshift.
//
// Two relativistic effects color each disk photon:
//
//   1. Gravitational redshift — photons climbing out of the potential well lose
//      energy. Deep near the fast-spinning ISCO, this is severe.
//
//   2. Relativistic Doppler (orbital motion) — the left side of the disk
//      (prograde approach) blue-shifts. The right side red-shifts.
//      At a = 0.9M, the frequency ratio spans ~0.2–2.5 across the disk,
//      producing the bright/dim asymmetry that distinguishes Kerr from Schwarzschild.
//
// Combined into a single frequency ratio ν_obs/ν_emit that modulates
// both temperature (T ∝ ν) and brightness (I ∝ ν³).
//
// Reference: James et al. (2015) — DNEG/Interstellar rendering paper.

#include <cuda_runtime.h>
#include <math.h>
#include "params.h"

// ── Blackbody spectrum → sRGB ──────────────────────────────────────────────
//
// Piecewise fit to Planck's law integrated over sRGB primaries.
// Valid 1000K–40000K.  Tanner Helland (2012), adapted for GPU single precision.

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
//
// T(r) ∝ (r_isco/r)^(3/4) · (1 - √(r_isco/r))^(1/4)
// Peaks at r ≈ 1.36 r_isco, falls as r^(-3/4) at large r.

__device__ float diskTemperature(float r, float r_isco, float T_peak) {
    if (r <= r_isco) return 0.0f;
    float x  = r_isco / r;
    float T4 = x*x*x * (1.0f - sqrtf(x));
    T4 = fmaxf(0.0f, T4);
    return T_peak * powf(T4, 0.25f);
}

// ── Combined Doppler + gravitational frequency ratio ──────────────────────
//
// ν_obs / ν_emit for a photon (E, L) striking a circular Keplerian orbit at r.
//
// The emitter (disk gas) has 4-velocity: u^μ ∝ (1, 0, 0, Ω)
//   Ω = M^(1/2) / (r^(3/2) + a M^(1/2))  — prograde Keplerian angular velocity
//
// Frequency ratio = (-g_μν p^μ u^ν)_obs / (-g_μν p^μ u^ν)_emit
//
// Simplified for equatorial disk (θ = π/2, cos θ = 0):
//   Σ = r²,  Δ = r²-2Mr+a²,  A = (r²+a²)²-Δa²
//
// u^t normalized so u_t = -E_circ where E_circ = (Δ-aΩ(r²+a²)) / √(Σ(Δ-Ω²(r²+a²)²/Δ+...))
//
// For the ratio ν_obs/ν_emit, we use the compact form:
//   ratio = (E - Ω·L) / (E_circ · u^t · (-g_tt + ω_ZAMO g_tφ...))
//
// Practical implementation (equatorial orbit):
//   Σeq = r², Δ = r²-2Mr+a²
//   A_eq = (r²+a²)² - Δa²
//   Ω = √M / (r^(3/2) + a√M)
//   grav_td = √(Δ Σeq / A_eq)                      ← combined time-dilation factor
//   doppler = (E - Ω L) / (E · grav_td)             ← ν_obs/ν_emit

__device__ float freqRatio(float r, float E, float L, float M, float a) {
    float r2   = r * r;
    float a2   = a * a;
    float rpa2 = r2 + a2;

    // Equatorial Kerr functions (θ = π/2, so Σ = r², cos θ = 0)
    float Del  = r2 - 2.0f*M*r + a2;
    float A_eq = rpa2*rpa2 - Del*a2;    // A at equator (sin²θ = 1)

    // Prograde Keplerian Ω (Bardeen et al. 1972, eq. 2.16)
    float sqrtM = sqrtf(fmaxf(M, 0.0f));
    float r32   = r * sqrtf(r);         // r^(3/2)
    float Omega = sqrtM / (r32 + a*sqrtM);

    // Time-dilation factor for circular equatorial orbit:
    //   grav_td = √(Σ Δ / A)  at θ = π/2 = √(r² Δ / A_eq)
    float grav_td = sqrtf(fmaxf(1e-10f, r2 * Del / A_eq));

    // ν_obs / ν_emit = (E - Ω L) / (E · grav_td)
    float emit_factor = grav_td;
    float obs_factor  = (E - Omega*L) / fmaxf(E, 1e-10f);

    return obs_factor / fmaxf(emit_factor, 1e-10f);
}

// ── Disk color ─────────────────────────────────────────────────────────────

__device__ float3 diskColor(float r_hit, float E, float L, const KerrParams& p) {
    float T_emit = diskTemperature(r_hit, p.r_disk_in, p.disk_temp);
    if (T_emit < 100.0f) return make_float3(0.0f, 0.0f, 0.0f);

    float ratio = freqRatio(r_hit, E, L, p.M, p.a);
    ratio = fmaxf(0.08f, fminf(2.8f, ratio));

    float T_obs = T_emit * ratio;
    float3 color = blackbodyRGB(T_obs);

    // Specific intensity transforms as I ∝ ν³
    float brightness = ratio * ratio * ratio;
    brightness = fmaxf(0.0f, fminf(3.0f, brightness));

    // Radial falloff: brightest at ISCO
    float span    = fmaxf(p.r_disk_out - p.r_disk_in, 1.0f);
    float radFade = expf(-2.0f * (r_hit - p.r_disk_in) / span);

    // Smooth outer edge — prevents hard staircase boundary
    float outerT = (p.r_disk_out - r_hit) / fmaxf(span * 0.12f, 0.1f);
    float outerFade = fminf(1.0f, fmaxf(0.0f, outerT));

    const float GAIN = 0.9f;

    return make_float3(
        fminf(1.0f, color.x * brightness * radFade * outerFade * GAIN),
        fminf(1.0f, color.y * brightness * radFade * outerFade * GAIN),
        fminf(1.0f, color.z * brightness * radFade * outerFade * GAIN)
    );
}

// ── Background starfield ───────────────────────────────────────────────────
//
// Pixel-coordinate hash — same approach as Schwarzschild (avoids momentum-based
// hash which produces degenerate seeds for many photons).

__device__ float3 starfield(int px, int py, float L, float E) {
    // Primary seed from pixel coordinates — guaranteed unique & well-distributed
    unsigned int h = (unsigned int)(px * 2654435761u) ^ (unsigned int)(py * 2246822519u);
    // Secondary mix from photon angular momentum (directional color variation)
    h ^= __float_as_uint(L) * 0x9e3779b9u;
    // Wang hash
    h  = (h ^ (h >> 16)) * 0x45d9f3bu;
    h  = (h ^ (h >> 16)) * 0x45d9f3bu;
    h ^= (h >> 16);

    // ~0.8% star density
    float duty = (h & 0xFFu) / 255.0f;
    if (duty > 0.008f) return make_float3(0.0f, 0.0f, 0.0f);

    float brightness = 0.3f + 0.7f * (float)((h >> 8) & 0xFFu) / 255.0f;

    float tint = (float)((h >> 16) & 0xFFu) / 255.0f;
    float3 color;
    if (tint < 0.5f)
        color = make_float3(0.85f, 0.90f, 1.00f);  // O/B blue-white
    else if (tint < 0.8f)
        color = make_float3(1.00f, 0.95f, 0.80f);  // G sun-like
    else
        color = make_float3(1.00f, 0.75f, 0.50f);  // K/M orange-red

    return make_float3(color.x*brightness, color.y*brightness, color.z*brightness);
}
