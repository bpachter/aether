// Schwarzschild coloring — disk emission and background starfield.
//
// Phase 1 includes gravitational redshift coloring of the accretion disk.
// Relativistic Doppler shift (from orbital motion) is Phase 3.
//
// The disk glows because infalling gas heats to extreme temperatures
// through viscous friction and magnetic turbulence. The radial temperature
// profile follows an approximate power law peaking at the ISCO.

#include <cuda_runtime.h>
#include <math.h>
#include "params.h"

// ── Blackbody spectrum → sRGB ──────────────────────────────────────────────
//
// Maps temperature T (Kelvin) to approximate RGB color via a piecewise fit
// to Planck's radiation law integrated over the sRGB primaries.
// Based on Tanner Helland's algorithm (2012), adapted for single-precision GPU.
// Valid range: 1000K - 40000K

__device__ float3 blackbodyRGB(float T) {
    T = fmaxf(1000.0f, fminf(40000.0f, T));
    float t = T / 100.0f;
    float r, g, b;

    // Red channel
    if (t <= 66.0f) {
        r = 1.0f;
    } else {
        r = 1.2929f * powf(t - 60.0f, -0.1332f);
        r = fmaxf(0.0f, fminf(1.0f, r));
    }

    // Green channel
    if (t <= 66.0f) {
        g = 0.3900816f * logf(t) - 0.6318415f;
        g = fmaxf(0.0f, fminf(1.0f, g));
    } else {
        g = 1.1298909f * powf(t - 60.0f, -0.0755148f);
        g = fmaxf(0.0f, fminf(1.0f, g));
    }

    // Blue channel
    if (t >= 66.0f) {
        b = 1.0f;
    } else if (t <= 19.0f) {
        b = 0.0f;
    } else {
        b = 0.5432068f * logf(t - 10.0f) - 1.1962541f;
        b = fmaxf(0.0f, fminf(1.0f, b));
    }

    return make_float3(r, g, b);
}

// ── Disk temperature profile ───────────────────────────────────────────────
//
// Approximate Novikov-Thorne temperature profile for a thin accretion disk:
//   T(r) ∝ (r/r_isco)^(-3/4) * (1 - sqrt(r_isco/r))^(1/4)
//
// Peaks at r ≈ 1.36 * r_isco, drops as r^(-3/4) at large r.
// For stellar-mass black holes: T_peak ~ 10^6 - 10^7 K.

__device__ float diskTemperature(float r, float r_isco, float T_peak) {
    if (r < r_isco) return 0.0f;
    float x    = r_isco / r;
    float T4   = x * x * x * (1.0f - sqrtf(x));  // proportional to T^4
    T4 = fmaxf(0.0f, T4);
    return T_peak * powf(T4, 0.25f);
}

// ── Gravitational redshift ─────────────────────────────────────────────────
//
// A photon emitted at radius r and received by an observer at r_obs:
//   nu_obs / nu_emit = sqrt(f(r_emit) / f(r_obs))
//
// Temperature transforms as frequency (T_obs = T_emit * nu_obs/nu_emit).
// Disk material deep in the potential well appears cooler — redder — to us.

__device__ float gravRedshiftFactor(float r_emit, float r_obs, float M) {
    float f_emit = lapse(r_emit, M);
    float f_obs  = lapse(r_obs,  M);
    return sqrtf(fmaxf(1e-6f, f_emit / f_obs));
}

// ── Disk color ─────────────────────────────────────────────────────────────

__device__ float3 diskColor(float r_hit, const SchwarzschildParams& p) {
    float T_emit = diskTemperature(r_hit, p.r_disk_in, p.disk_temp);
    if (T_emit < 100.0f) return make_float3(0.0f, 0.0f, 0.0f);

    // Apply gravitational redshift: disk material close to horizon appears cooler
    float z      = gravRedshiftFactor(r_hit, p.r_obs, p.M);
    float T_obs  = T_emit * z;

    // Color from blackbody spectrum
    float3 color = blackbodyRGB(T_obs);

    // Brightness: specific intensity transforms as nu^3 (radiative transfer invariant I/nu^3)
    // I_obs / I_emit = (nu_obs / nu_emit)^3 = z^3
    float brightness = z * z * z;

    // Radial brightness falloff: brightens toward ISCO, dims at outer edge
    float radFade = expf(-1.5f * (r_hit - p.r_disk_in) / (p.r_disk_out - p.r_disk_in));

    // Boost overall brightness for visual impact
    const float GAIN = 1.2f;

    return make_float3(
        fminf(1.0f, color.x * brightness * radFade * GAIN),
        fminf(1.0f, color.y * brightness * radFade * GAIN),
        fminf(1.0f, color.z * brightness * radFade * GAIN)
    );
}

// ── Background starfield ───────────────────────────────────────────────────
//
// Procedural star catalog keyed on pixel (x,y) so every pixel gets a unique,
// well-distributed hash regardless of escape momentum values.
// ~1.5% density — sparse bright dots on deep black, subtle B/G/K color variation.

__device__ float3 starfield(int px, int py, float L, float E) {
    // Primary seed: pixel coordinates — guaranteed unique, well-distributed
    unsigned int h = (unsigned int)(px * 2654435761u) ^ (unsigned int)(py * 2246822519u);
    // Mix in secondary seed from conserved quantities for directional color variation
    h ^= __float_as_uint(L) * 0x9e3779b9u;
    // Wang hash to scatter bits
    h  = (h ^ (h >> 16)) * 0x45d9f3b;
    h  = (h ^ (h >> 16)) * 0x45d9f3b;
    h ^= (h >> 16);

    // ~0.8% of pixels are stars — sparse field on deep black
    float duty = (h & 0xFFu) / 255.0f;
    if (duty > 0.008f) return make_float3(0.0f, 0.0f, 0.0f);  // empty sky

    // Star brightness varies
    float brightness = ((h >> 8) & 0xFF) / 255.0f;
    brightness = 0.3f + 0.7f * brightness;  // 0.3 - 1.0 range

    // Subtle color temperature: mix of blue-white hot stars and orange cool stars
    float tint = ((h >> 16) & 0xFF) / 255.0f;  // 0 = blue, 1 = orange
    float3 color;
    if (tint < 0.5f) {
        // Blue-white (O/B type, ~15000K)
        color = make_float3(0.85f, 0.90f, 1.00f);
    } else if (tint < 0.8f) {
        // Yellow-white (G type, ~6000K, sun-like)
        color = make_float3(1.00f, 0.95f, 0.80f);
    } else {
        // Orange-red (K/M type, ~4000K)
        color = make_float3(1.00f, 0.75f, 0.50f);
    }

    return make_float3(
        color.x * brightness,
        color.y * brightness,
        color.z * brightness
    );
}
