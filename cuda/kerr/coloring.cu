// Relativistic coloring — Doppler shift and gravitational redshift for the accretion disk.
//
// Two physically real effects color every photon that intersects the disk:
//
//   1. Doppler Effect (orbital motion of disk material)
//      Approaching material (left of BH from equatorial observer) blue-shifts — hotter, brighter.
//      Receding material (right of BH) red-shifts — cooler, dimmer.
//      This asymmetry is the most visually striking feature of a Kerr render.
//
//   2. Gravitational Redshift (proximity to the mass)
//      Photons climbing out of the gravity well lose energy, shifting toward red.
//      Heavy redshift near the event horizon regardless of orbital direction.
//
// Implementation follows James et al. (2015) — the Interstellar rendering paper.

#include <cuda_runtime.h>
#include <math.h>
#include "params.h"

// ── Blackbody spectrum ─────────────────────────────────────────────────────
//
// Maps a temperature T (Kelvin) to an approximate RGB color via
// a piecewise fit to Planck's radiation law projected onto sRGB.
// Based on Tanner Helland's algorithm (2012) adapted for GPU.

__device__ float3 blackbodyToRGB(float T) {
    T = fmaxf(1000.0f, fminf(40000.0f, T));
    float t = T / 100.0f;

    float r, g, b;

    // Red
    if (t <= 66.0f)
        r = 1.0f;
    else
        r = fmaxf(0.0f, fminf(1.0f, 1.2929362f * powf(t - 60.0f, -0.1332047592f)));

    // Green
    if (t <= 66.0f)
        g = fmaxf(0.0f, fminf(1.0f, (0.39008157876f * logf(t) - 0.63184144378f) / 255.0f * 255.0f));
    else
        g = fmaxf(0.0f, fminf(1.0f, 1.1298908609f * powf(t - 60.0f, -0.0755148492f)));

    // Blue
    if (t >= 66.0f)
        b = 1.0f;
    else if (t <= 19.0f)
        b = 0.0f;
    else
        b = fmaxf(0.0f, fminf(1.0f, (0.54320678911f * logf(t - 10.0f) - 1.19625408914f)));

    return make_float3(r, g, b);
}

// ── Keplerian orbital velocity ─────────────────────────────────────────────
//
// For circular equatorial orbits in Kerr spacetime:
//   Omega = (M^(1/2)) / (r^(3/2) +- a*M^(1/2))
//   + for prograde (co-rotating), - for retrograde
// From Bardeen, Press & Teukolsky (1972), equation 2.16.

__device__ float keplerianOmega(float r, float M, float a) {
    float sqrtM = sqrtf(M);
    return sqrtM / (powf(r, 1.5f) + a * sqrtM);  // prograde
}

// ── Doppler + gravitational redshift factor ────────────────────────────────
//
// freq_ratio = nu_obs / nu_emitted
// Combines special-relativistic Doppler (from orbital velocity v)
// and gravitational redshift (from position in potential well).
//
// Simplified formula for equatorial observer, equatorial disk:
//   freq_ratio = sqrt(1 - 3M/r) / (1 - Omega * L/E)
// where L/E is the specific angular momentum of the photon.
//
// For a full treatment, compute the 4-velocity of disk material and
// compute the ratio of photon frequency in the emitter frame vs. observer frame
// using the inner product: nu = -g_ab * p^a * u^b

__device__ float freqRatio(
    const float4& diskPos,
    const float4& photonMom,
    const KerrParams& p)
{
    float r = diskPos.y;
    float M = p.M;
    float a = p.a;

    float Omega = keplerianOmega(r, M, a);

    // Gravitational time dilation factor (approximate — equatorial)
    float grav = sqrtf(fmaxf(1e-6f, 1.0f - 3.0f * M / r + 2.0f * a * sqrtf(M) / powf(r, 1.5f)));

    // Doppler factor from photon azimuthal momentum and disk orbital velocity
    // phi-component of photon momentum relative to pt gives azimuthal direction
    float L_over_E = photonMom.w / (-photonMom.x + 1e-10f);  // pphi / pt
    float dopplerDenom = fmaxf(1e-4f, 1.0f - Omega * L_over_E);

    return grav / dopplerDenom;
}

// ── Disk temperature profile ───────────────────────────────────────────────
//
// A simple power-law temperature profile with peak at the ISCO.
// T(r) = T_max * (r_isco / r)^0.75  for r >= r_isco
//
// Real accretion disks follow the Shakura-Sunyaev alpha-disk model, which
// gives a temperature that peaks at ~1.36 * r_isco and drops as r^(-3/4) at large r.
// T_max ~ 10^6 - 10^7 K for stellar-mass black holes.

__device__ float diskTemperature(float r, float r_isco) {
    const float T_MAX = 5.0e6f;  // peak temperature at ISCO in Kelvin
    float ratio = r_isco / fmaxf(r, r_isco);
    return T_MAX * powf(ratio, 0.75f);
}

// ── Main disk coloring function ────────────────────────────────────────────

__device__ float3 diskColor(const float4& pos, const float4& mom, const KerrParams& p) {
    float r = pos.y;

    // Base temperature from radial profile
    float T_base = diskTemperature(r, p.r_disk_in);

    // Apply relativistic frequency ratio to effective temperature
    float ratio = freqRatio(pos, mom, p);
    ratio = fmaxf(0.01f, fminf(10.0f, ratio));  // clamp to sane range

    // Blue-shifted material is hotter (approaching side), red-shifted cooler
    float T_obs = T_base * ratio;

    float3 color = blackbodyToRGB(T_obs);

    // Brightness: I ∝ nu^3 (specific intensity transforms as nu^3)
    float brightness = ratio * ratio * ratio;
    brightness = fmaxf(0.0f, fminf(4.0f, brightness));

    // Radial brightness falloff: disk is brightest at ISCO
    float radFade = expf(-0.5f * (r - p.r_disk_in) / (p.r_disk_out - p.r_disk_in));

    return make_float3(
        color.x * brightness * radFade,
        color.y * brightness * radFade,
        color.z * brightness * radFade
    );
}

// ── Background starfield ───────────────────────────────────────────────────
//
// Simple procedural starfield based on photon escape direction.
// Real implementation would sample an HDR starmap texture (Hipparcos catalog).
// Placeholder: sparse bright dots on black.

__device__ float3 starfield(const float4& mom) {
    // Use photon momentum direction as a hash seed
    unsigned int hash = (unsigned int)(mom.y * 1000.0f) ^ (unsigned int)(mom.z * 2000.0f);
    hash = hash ^ (hash >> 16);
    hash *= 0x45d9f3b;
    hash = hash ^ (hash >> 16);

    float brightness = ((hash & 0xFF) < 3) ? (float)(hash & 0xFF) / 3.0f * 0.9f + 0.1f : 0.0f;
    float tint = ((hash >> 8) & 0x3) / 3.0f;  // subtle color variation

    // Slightly blue-tinted hot stars, slightly orange cool stars
    return make_float3(
        brightness * (0.85f + 0.15f * tint),
        brightness * 0.9f,
        brightness * (0.85f + 0.15f * (1.0f - tint))
    );
}
