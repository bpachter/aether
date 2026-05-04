import MathBlock from '../components/MathBlock'
import styles from './Exhibit.module.css'

const KERR_METRIC = `
  ds^2 = -\\left(1 - \\frac{2Mr}{\\Sigma}\\right)dt^2
  - \\frac{4Mar\\sin^2\\!\\theta}{\\Sigma}\\,dt\\,d\\phi
  + \\frac{\\Sigma}{\\Delta}\\,dr^2
  + \\Sigma\\,d\\theta^2
  + \\left(r^2 + a^2 + \\frac{2Ma^2 r\\sin^2\\!\\theta}{\\Sigma}\\right)\\sin^2\\!\\theta\\,d\\phi^2
`.trim()

const SIGMA_DEF = `\\Sigma = r^2 + a^2\\cos^2\\!\\theta`
const DELTA_DEF = `\\Delta = r^2 - 2Mr + a^2`
const NULL_GEODESIC = `ds^2 = 0`
const DOPPLER = `\\nu_{\\rm obs} = \\nu_{\\rm em}\\sqrt{\\frac{1 - v/c}{1 + v/c}}\\cdot\\frac{1}{\\sqrt{1 - 2M/r}}`
const PHOTON_SPHERE = `r_{\\rm ph} = 3M \\quad (\\text{Schwarzschild limit})`

export default function KerrBlackHole() {
  return (
    <main className={styles.page}>
      {/* ── Hero ── */}
      <header className={styles.hero}>
        <div className="container">
          <div className={styles.breadcrumb}>
            <span className="text-muted mono">Observatory</span>
            <span className="text-muted"> / </span>
            <span className="text-accent mono">Relativistic</span>
          </div>

          <div className={styles.heroContent}>
            <div>
              <div className={styles.phaseTag}>
                <span className="badge badge-phase">Phase 2</span>
                <span className="badge badge-live">Live</span>
              </div>
              <h1 className={`${styles.title} display`}>Kerr Black Hole</h1>
              <p className={styles.subtitle}>
                A rotating mass warping spacetime — Doppler-shifted accretion disk,
                frame dragging, and asymmetric gravitational lensing.
              </p>
            </div>

            <div className={styles.stats}>
              <Stat label="Kernel" value="renderKerr.cu" />
              <Stat label="Spin" value="a = 0.9M" note="Highly rotating" />
              <Stat label="Horizon" value="r₊ = 1.436M" />
              <Stat label="ISCO" value="r = 2.321M" note="vs 6M Schwarzschild" />
              <Stat label="Render time" value="16.8ms" note="RTX 4090" />
              <Stat label="Integrator" value="RK4" note="Kerr Hamilton's eqs" />
            </div>
          </div>
        </div>
      </header>

      {/* ── Render ── */}
      <section className={`${styles.section} container`}>
        <img
          src="/renders/kerr.png"
          alt="Kerr black hole — rotating at a=0.9M — Doppler-shifted accretion disk, asymmetric shadow, and photon ring rendered on RTX 4090"
          style={{
            width: '100%',
            borderRadius: 'var(--radius-lg)',
            border: '1px solid var(--border)',
            display: 'block',
          }}
        />
        <p style={{ marginTop: 12, fontSize: '0.75rem', fontFamily: 'var(--font-mono)', color: 'var(--text-muted)', letterSpacing: '0.04em' }}>
          RTX 4090 · 1920×1080 · 16.8ms · 2,088,960 photons · RK4 Kerr geodesic integrator · a=0.9M · θ=77° · 6500K disk
        </p>
      </section>

      {/* ── The Metric ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>The Kerr Metric</h2>
        <p className={styles.prose}>
          The Kerr metric describes the geometry of spacetime around a rotating mass.
          Published by Roy Kerr in 1963, it is one of the most important exact solutions
          to Einstein's field equations and the most physically realistic model of a real black hole —
          since all observed black holes rotate.
        </p>
        <p className={styles.prose}>
          In Boyer-Lindquist coordinates, the spacetime interval is:
        </p>
        <MathBlock math={KERR_METRIC} />

        <p className={styles.prose}>Where the key geometric quantities are:</p>
        <div className={styles.eqRow}>
          <div>
            <p className={styles.eqLabel}>Sigma — radial-polar mixing term</p>
            <MathBlock math={SIGMA_DEF} />
          </div>
          <div>
            <p className={styles.eqLabel}>Delta — discriminant governing the horizon</p>
            <MathBlock math={DELTA_DEF} />
          </div>
        </div>

        <div className={styles.varTable}>
          <table>
            <thead>
              <tr>
                <th>Variable</th>
                <th>Meaning</th>
                <th>Limits</th>
              </tr>
            </thead>
            <tbody>
              <tr><td><code>M</code></td><td>Black hole mass (geometric units: G=c=1)</td><td>—</td></tr>
              <tr><td><code>a</code></td><td>Spin parameter — angular momentum per unit mass (a = J/M)</td><td>0 ≤ a ≤ M</td></tr>
              <tr><td><code>a = 0</code></td><td>Schwarzschild (non-rotating) limit</td><td>—</td></tr>
              <tr><td><code>a = M</code></td><td>Maximally spinning Kerr — extremal case</td><td>—</td></tr>
            </tbody>
          </table>
        </div>
      </section>

      {/* ── Geodesics ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>Null Geodesics — How Photons Travel</h2>
        <p className={styles.prose}>
          A photon follows a <em>null geodesic</em> — a path through spacetime where the
          spacetime interval vanishes:
        </p>
        <MathBlock math={NULL_GEODESIC} />
        <p className={styles.prose}>
          The renderer integrates these geodesic equations <strong>backwards from the camera</strong>:
          each thread starts at a pixel, fires a photon backward along the line of sight, and traces
          it through the curved Kerr geometry until it either:
        </p>
        <ul className={styles.list}>
          <li>Crosses the <strong>event horizon</strong> — thread writes black</li>
          <li>Intersects the <strong>accretion disk</strong> — thread computes disk color with relativistic corrections</li>
          <li>Escapes to infinity — thread samples the background starfield, lensed by gravity</li>
        </ul>

        <h3 className={styles.subsectionTitle}>Per-Frame Render Pipeline</h3>
        <table>
          <thead>
            <tr><th>Step</th><th>Description</th></tr>
          </thead>
          <tbody>
            <tr><td className="mono">1. Ray Setup</td><td>Convert pixel (x,y) to initial photon 4-momentum in Kerr geometry</td></tr>
            <tr><td className="mono">2. Geodesic Integration</td><td>4th-order Runge-Kutta ODE solver per thread through Kerr spacetime</td></tr>
            <tr><td className="mono">3. Intersection Tests</td><td>Event horizon? Accretion disk? Escaped to infinity?</td></tr>
            <tr><td className="mono">4. Doppler + Redshift</td><td>Relativistic frequency shift applied to disk emission color</td></tr>
            <tr><td className="mono">5. Starfield Lensing</td><td>Background stars distorted by gravitational lensing of escaped photons</td></tr>
            <tr><td className="mono">6. Frame Write</td><td>RGB value written to GPU frame buffer, exported via stb_image_write</td></tr>
            <tr><td className="mono">7. Animation Loop</td><td>Observer inclination sweeps across N frames → FFmpeg WebM loop</td></tr>
          </tbody>
        </table>
      </section>

      {/* ── CUDA Architecture ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>CUDA Architecture</h2>
        <p className={styles.prose}>
          For a 1920×1080 render, the GPU launches <strong>2,073,600 threads simultaneously</strong> —
          one per pixel. Each thread is a photon. The RTX 4090's 16,384 CUDA cores process them in
          approximately 127 simultaneous batches. This is not incrementally faster than a CPU ray tracer.
          It is categorically different.
        </p>

        <h3 className={styles.subsectionTitle}>Thread Hierarchy</h3>
        <table>
          <thead>
            <tr><th>Level</th><th>Description</th><th>Dimensions</th></tr>
          </thead>
          <tbody>
            <tr><td>Grid</td><td>The entire image — one grid per kernel launch</td><td>120 × 68 blocks</td></tr>
            <tr><td>Block</td><td>A 16×16 tile of pixels — 256 threads per block</td><td>16 × 16 threads</td></tr>
            <tr><td>Thread</td><td>A single pixel — one photon, one complete geodesic integration</td><td>1 thread</td></tr>
          </tbody>
        </table>

        <pre>{`dim3 blockDim(16, 16);          // 256 threads per block
dim3 gridDim(120, 68);          // ceil(1920/16) x ceil(1080/16)
// total: 120 * 68 * 256 = 2,088,960 threads launched

renderKerr<<<gridDim, blockDim>>>(frameBuffer, params, width, height);`}</pre>

        <h3 className={styles.subsectionTitle}>Memory Hierarchy</h3>
        <table>
          <thead>
            <tr><th>Memory Type</th><th>Speed</th><th>Scope</th><th>Aether Usage</th></tr>
          </thead>
          <tbody>
            <tr><td>Registers</td><td className="text-accent">Fastest</td><td>Per-thread</td><td>Photon position, momentum, RK4 state (8 floats)</td></tr>
            <tr><td>Shared Memory</td><td className="text-accent">Very Fast</td><td>Per-block</td><td>Precomputed trig values shared across 256-thread block</td></tr>
            <tr><td>Constant Memory</td><td>Fast (cached)</td><td>All threads</td><td>M, a, observer position, camera params — read-only</td></tr>
            <tr><td>Texture Memory</td><td>Fast (cached)</td><td>All threads</td><td>Accretion disk temperature and color lookup tables</td></tr>
            <tr><td>Global Memory</td><td className="text-muted">Slowest</td><td>All threads</td><td>Output frame buffer — written once per thread</td></tr>
          </tbody>
        </table>

        <h3 className={styles.subsectionTitle}>The Geodesic Kernel</h3>
        <pre>{`__global__ void renderKerr(
    float3* frameBuffer,
    __constant__ KerrParams* p,
    int width, int height)
{
    int x = blockIdx.x * blockDim.x + threadIdx.x;
    int y = blockIdx.y * blockDim.y + threadIdx.y;
    if (x >= width || y >= height) return;

    float4 pos, mom;
    initPhoton(x, y, width, height, p, &pos, &mom);

    for (int step = 0; step < MAX_STEPS; step++) {
        rk4Step(&pos, &mom, p);
        if (hitHorizon(pos, p)) { frameBuffer[y*width+x] = BLACK;            return; }
        if (hitDisk(pos, p))    { frameBuffer[y*width+x] = diskColor(pos, mom, p); return; }
        if (escaped(pos))        { frameBuffer[y*width+x] = starfield(mom);   return; }
    }
    frameBuffer[y*width+x] = BLACK;
}`}</pre>
      </section>

      {/* ── Relativistic Coloring ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>Relativistic Coloring</h2>
        <p className={styles.prose}>
          Two physically real relativistic effects color the accretion disk. Without them,
          the disk looks uniformly lit. With them, it looks like Gargantua.
        </p>

        <div className={styles.twoCol}>
          <div className={styles.physicsBlock}>
            <h3 className={styles.subsectionTitle}>Doppler Effect</h3>
            <p className={styles.prose}>
              The disk material orbits at relativistic speeds. Material on the approaching
              side blue-shifts — hotter, brighter. Material on the receding side red-shifts —
              cooler, dimmer. The asymmetry is the most visually striking feature of any Kerr render.
            </p>
            <MathBlock math={DOPPLER} />
          </div>
          <div className={styles.physicsBlock}>
            <h3 className={styles.subsectionTitle}>Gravitational Redshift</h3>
            <p className={styles.prose}>
              Photons climbing out of the gravity well lose energy, shifting toward red.
              Material very close to the event horizon is heavily redshifted regardless
              of orbital direction — producing the characteristic bright crescent and dim ring.
            </p>
            <MathBlock math={PHOTON_SPHERE} />
          </div>
        </div>
      </section>

      {/* ── Thread Divergence ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>Thread Divergence — The Hidden Performance Killer</h2>
        <p className={styles.prose}>
          GPU threads execute in groups of 32 called <strong>warps</strong>. Every thread in a warp
          must execute the same instruction simultaneously. When threads diverge — different branches,
          different loop termination counts — the GPU secretly serializes them and discards results
          it does not need. You pay full compute cost for both branches.
        </p>
        <p className={styles.prose}>
          For the Kerr renderer, divergence is structural and unavoidable. Some photons hit the disk
          after 50 integration steps. Others require 800 steps to escape. Mitigation strategies:
        </p>
        <ul className={styles.list}>
          <li>Sort rays by expected path length before kernel launch — minimizes within-warp divergence</li>
          <li>Use <code>__ballot_sync()</code> to check if the entire warp has terminated before breaking</li>
          <li>16×16 blocks typically outperform 32×32 for divergent kernels — smaller blocks, fewer threads diverging together</li>
          <li>Profile with NVIDIA Nsight Compute — the warp efficiency metric quantifies actual divergence cost</li>
        </ul>
      </section>
    </main>
  )
}

function Stat({ label, value, note }: { label: string; value: string; note?: string }) {
  return (
    <div className={styles.stat}>
      <span className={styles.statLabel}>{label}</span>
      <span className={styles.statValue}>{value}</span>
      {note && <span className={styles.statNote}>{note}</span>}
    </div>
  )
}
