// Kerr null geodesic integrator — Hamilton's equations in Boyer-Lindquist coordinates.
//
// State vector: (r, θ, pr, pθ) — 4 floats per photon, all in GPU registers.
// Conserved quantities E = -pt and L = pφ allow dimensional reduction from
// 8-component (t,r,θ,φ,pt,pr,pθ,pφ) to just these 4.
//
// The Hamiltonian for a null geodesic is:
//   2H = g^μν pμ pν = g^tt pt² + 2g^tφ pt pφ + g^rr pr² + g^θθ pθ² + g^φφ pφ² = 0
//
// Substituting pt = -E, pφ = L:
//   2H = g^tt E² - 2g^tφ EL + g^rr pr² + g^θθ pθ² + g^φφ L²
//
// Hamilton's equations:
//   dr/dλ    = ∂H/∂pr   = g^rr pr
//   dθ/dλ    = ∂H/∂pθ   = g^θθ pθ
//   dpr/dλ   = -∂H/∂r
//   dpθ/dλ   = -∂H/∂θ
//
// Partial derivatives computed via the log-derivative identity:
//   ∂g^tt/∂r  = g^tt  · (A'/A - Σ'/Σ - Δ'/Δ)
//   ∂g^tφ/∂r  = g^tφ  · (1/r  - Σ'/Σ - Δ'/Δ)
//   ∂g^rr/∂r  = g^rr  · (Δ'/Δ - Σ'/Σ)
//   ∂g^θθ/∂r  = g^θθ  · (-Σ'/Σ)
//   ∂g^φφ/∂r  = g^φφ  · (N'/N - Σ'/Σ - Δ'/Δ)
//   ∂g^tt/∂θ  = g^tt  · (Aθ/A - Σθ/Σ)
//   ∂g^tφ/∂θ  = g^tφ  · (-Σθ/Σ)
//   ∂g^rr/∂θ  = g^rr  · (-Σθ/Σ)
//   ∂g^θθ/∂θ  = g^θθ  · (-Σθ/Σ)
//   ∂g^φφ/∂θ  = g^φφ  · (Nθ/N - Σθ/Σ - 2cosθ/sinθ)
//
// Reference: Bardeen, Press & Teukolsky (1972); James et al. (2015) Interstellar paper.

#include <cuda_runtime.h>
#include <math.h>
#include "params.h"

// ── Geodesic derivatives ───────────────────────────────────────────────────

__device__ void kerrDerivatives(
    float r, float theta, float pr, float ptheta,
    float E, float L, float M, float a,
    float& dr_dl, float& dtheta_dl, float& dpr_dl, float& dptheta_dl)
{
    float s    = sinf(theta);
    float c    = cosf(theta);
    float s2   = s * s;
    float c2   = c * c;
    float r2   = r * r;
    float a2   = a * a;
    float rpa2 = r2 + a2;

    // Guard polar singularity (sin θ = 0).  Use 1e-4 floor to prevent cotT blow-up.
    if (s2 < 1e-4f * 1e-4f) {
        s2 = 1e-4f * 1e-4f;
        s  = (s >= 0.0f) ? 1e-4f : -1e-4f;
    }

    // ── Metric quantities ──────────────────────────────────────────────────
    float Sig = r2 + a2*c2;          // Σ = r² + a²cos²θ
    float Del = r2 - 2.0f*M*r + a2;  // Δ = r² - 2Mr + a²
    float A_  = rpa2*rpa2 - Del*a2*s2; // A = (r²+a²)² - Δa²sin²θ
    float N_  = Del - a2*s2;           // N = Δ - a²sin²θ = r²-2Mr+a²cos²θ

    // Guard against coordinate singularities
    float invSig = 1.0f / fmaxf(Sig, 1e-10f);
    float invDel = 1.0f / (fabsf(Del) > 1e-10f ? Del : copysignf(1e-10f, Del));
    float invA   = 1.0f / fmaxf(A_, 1e-10f);
    // N can be negative inside the ergosphere — protect sign
    float invN   = 1.0f / (fabsf(N_) > 1e-8f ? N_ : copysignf(1e-8f, N_));

    // ── Inverse metric components ──────────────────────────────────────────
    float gtt   = -A_   * invSig * invDel;
    float gtph  = -2.0f*M*a*r * invSig * invDel;
    float grr   =  Del  * invSig;
    float gthth =  invSig;
    float gphph =  N_   * invSig * invDel / fmaxf(s2, 1e-8f);

    // ── Position derivatives ───────────────────────────────────────────────
    dr_dl     = grr   * pr;      // dr/dλ    = g^rr pr
    dtheta_dl = gthth * ptheta;  // dθ/dλ    = g^θθ pθ

    // ── r-derivatives of inverse metric (log-derivative identity) ──────────
    float dSig_dr = 2.0f * r;
    float dDel_dr = 2.0f * r - 2.0f * M;
    float dA_dr   = 4.0f*r*rpa2 - 2.0f*(r - M)*a2*s2;  // 4r(r²+a²) - 2(r-M)a²sin²θ
    // N' = Δ' = 2(r-M) since N = Δ - a²sin²θ and ∂(a²sin²θ)/∂r = 0
    float dN_dr   = dDel_dr;

    float dgtt_dr   = gtt   * (dA_dr*invA   - dSig_dr*invSig - dDel_dr*invDel);
    float dgtph_dr  = gtph  * (1.0f/r       - dSig_dr*invSig - dDel_dr*invDel);
    float dgrr_dr   = grr   * (dDel_dr*invDel - dSig_dr*invSig);
    float dgthth_dr = gthth * (-dSig_dr*invSig);
    float dgphph_dr = gphph * (dN_dr*invN   - dSig_dr*invSig - dDel_dr*invDel);

    // dpr/dλ = -½ ∂r(g^tt E² - 2g^tφ EL + g^rr pr² + g^θθ pθ² + g^φφ L²)
    dpr_dl = -0.5f * (dgtt_dr  * E*E
                    - 2.0f * dgtph_dr * E*L
                    + dgrr_dr  * pr*pr
                    + dgthth_dr * ptheta*ptheta
                    + dgphph_dr * L*L);

    // ── θ-derivatives of inverse metric ────────────────────────────────────
    // Σθ = ∂Σ/∂θ = -2a²sinθcosθ
    // Aθ = ∂A/∂θ = -Δ·∂(a²sin²θ)/∂θ = -2Δa²sinθcosθ
    // Nθ = ∂N/∂θ = -∂(a²sin²θ)/∂θ = -2a²sinθcosθ  (same as Σθ!)
    float Sig_th = -2.0f * a2 * s * c;   // ∂Σ/∂θ
    float A_th   = -2.0f * Del * a2 * s * c; // ∂A/∂θ
    // Nθ = Σθ (both equal -2a²sc)
    float N_th   = Sig_th;

    float cotT = c / fmaxf(fabsf(s), 3e-3f);  // cosθ/sinθ — clamp prevents blow-up at poles

    float dgtt_dth   = gtt   * (A_th*invA   - Sig_th*invSig);
    float dgtph_dth  = gtph  * (-Sig_th*invSig);
    float dgrr_dth   = grr   * (-Sig_th*invSig);
    float dgthth_dth = gthth * (-Sig_th*invSig);
    // The extra -2cotθ comes from ∂(1/sin²θ)/∂θ = -2cosθ/sin³θ = -2cotθ/sin²θ
    float dgphph_dth = gphph * (N_th*invN - Sig_th*invSig - 2.0f*cotT);

    // dpθ/dλ = -½ ∂θ(...)
    dptheta_dl = -0.5f * (dgtt_dth  * E*E
                        - 2.0f * dgtph_dth * E*L
                        + dgrr_dth  * pr*pr
                        + dgthth_dth * ptheta*ptheta
                        + dgphph_dth * L*L);

    // Hard clamp on both derivatives prevents NaN/inf from coordinate singularities
    dpr_dl     = fmaxf(-1e4f, fminf(1e4f, dpr_dl));
    dptheta_dl = fmaxf(-1e4f, fminf(1e4f, dptheta_dl));
}

// ── 4th-order Runge-Kutta step ─────────────────────────────────────────────

__device__ void rk4Step(
    float& r, float& theta, float& pr, float& ptheta,
    float E, float L, float M, float a, float h)
{
    float dr1, dt1, dp1, dpt1;
    float dr2, dt2, dp2, dpt2;
    float dr3, dt3, dp3, dpt3;
    float dr4, dt4, dp4, dpt4;

    kerrDerivatives(r,              theta,             pr,              ptheta,             E, L, M, a, dr1, dt1, dp1, dpt1);
    kerrDerivatives(r+0.5f*h*dr1,  theta+0.5f*h*dt1, pr+0.5f*h*dp1,  ptheta+0.5f*h*dpt1, E, L, M, a, dr2, dt2, dp2, dpt2);
    kerrDerivatives(r+0.5f*h*dr2,  theta+0.5f*h*dt2, pr+0.5f*h*dp2,  ptheta+0.5f*h*dpt2, E, L, M, a, dr3, dt3, dp3, dpt3);
    kerrDerivatives(r+h*dr3,       theta+h*dt3,       pr+h*dp3,       ptheta+h*dpt3,       E, L, M, a, dr4, dt4, dp4, dpt4);

    float w = h / 6.0f;
    r      += w * (dr1  + 2.0f*dr2  + 2.0f*dr3  + dr4);
    theta  += w * (dt1  + 2.0f*dt2  + 2.0f*dt3  + dt4);
    pr     += w * (dp1  + 2.0f*dp2  + 2.0f*dp3  + dp4);
    ptheta += w * (dpt1 + 2.0f*dpt2 + 2.0f*dpt3 + dpt4);
}

// ── Termination conditions ─────────────────────────────────────────────────

__device__ bool hitHorizon(float r, float r_horizon) {
    return r <= r_horizon * 1.01f;
}

__device__ bool escaped(float r, float r_obs) {
    return r >= r_obs * 1.5f;
}

// Sign flip of cos(θ) detects equatorial plane crossing.
__device__ bool crossedDisk(float theta_prev, float theta_curr,
                             float r, const KerrParams& p)
{
    float c_prev = cosf(theta_prev);
    float c_curr = cosf(theta_curr);
    bool  crossed = (c_prev * c_curr) < 0.0f;
    return crossed && (r >= p.r_disk_in) && (r <= p.r_disk_out);
}

// ── Photon initialization ──────────────────────────────────────────────────
//
// Maps pixel (px, py) to initial state (r, θ, pr, pθ) + conserved (E, L).
//
// Observer sits at (r_obs, frame_theta, 0) in Boyer-Lindquist.
// Screen coordinates (dx, dy) give local photon direction in the ZAMO frame.
//
// For large r_obs the tetrad reduces to:
//   p_r      = n_r · √(Σ_obs / Δ_obs)
//   p_θ      = n_θ · √Σ_obs
//   L = p_φ  = n_φ · r_obs · sinθ_obs   (flat-space approximation, valid for r >> M)
//
// E is solved exactly from the null condition g^μν pμ pν = 0:
//   g^tt E² - 2g^tφ EL + (g^rr pr² + g^θθ pθ² + g^φφ L²) = 0
//   → E = [g^tφ L - √((g^tφ L)² - g^tt · S)] / g^tt
// where S = g^rr pr² + g^θθ pθ² + g^φφ L².

__device__ void initPhoton(
    int px, int py,
    const KerrParams& p,
    float& r0, float& theta0, float& pr0, float& ptheta0,
    float& E, float& L)
{
    float aspect = (float)p.width / (float)p.height;
    float dx = ((float)px / (float)(p.width  - 1) - 0.5f) * p.fov * aspect;
    float dy = ((float)py / (float)(p.height - 1) - 0.5f) * p.fov;

    // Local frame direction: (0,0) = center = straight toward BH
    float n_phi   =  dx;
    float n_theta = -dy;
    float n_r     = -sqrtf(fmaxf(0.0f, 1.0f - dx*dx - dy*dy));

    // Observer position
    float theta_obs = p.frame_theta;
    float c_obs = cosf(theta_obs);
    float s_obs = sinf(theta_obs);
    float r2_obs = p.r_obs * p.r_obs;
    float a2     = p.a * p.a;
    float M      = p.M;

    float Sig_obs = r2_obs + a2*c_obs*c_obs;
    float Del_obs = r2_obs - 2.0f*M*p.r_obs + a2;
    float A_obs   = (r2_obs+a2)*(r2_obs+a2) - Del_obs*a2*s_obs*s_obs;
    float N_obs   = Del_obs - a2*s_obs*s_obs;

    // Photon momentum from ZAMO tetrad (flat-space valid at r_obs >> M)
    r0      = p.r_obs;
    theta0  = theta_obs;
    pr0     = n_r     * sqrtf(Sig_obs / Del_obs);  // p_r from tetrad
    ptheta0 = n_theta * sqrtf(Sig_obs);             // p_θ from tetrad
    L       = n_phi   * p.r_obs * s_obs;            // p_φ = L (flat-space approximation)

    // Solve for E from null condition g^μν pμ pν = 0
    float invSig = 1.0f / Sig_obs;
    float invDel = 1.0f / Del_obs;
    float gtt   = -A_obs * invSig * invDel;
    float gtph  = -2.0f*M*p.a*p.r_obs * invSig * invDel;
    float grr   =  Del_obs * invSig;
    float gthth =  invSig;
    float gphph =  N_obs * invSig * invDel / fmaxf(s_obs*s_obs, 1e-8f);

    float S    = grr*pr0*pr0 + gthth*ptheta0*ptheta0 + gphph*L*L;
    float disc = sqrtf(fmaxf(0.0f, gtph*L*gtph*L - gtt*S));
    E = (gtph*L - disc) / gtt;  // future-directed root (E > 0)
}
