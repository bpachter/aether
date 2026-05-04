import MathBlock from '../components/MathBlock'
import styles from './Exhibit.module.css'

const SCHWARZSCHILD_METRIC = `
  ds^2 = -\\left(1 - \\frac{2M}{r}\\right)dt^2
  + \\left(1 - \\frac{2M}{r}\\right)^{-1}\\!dr^2
  + r^2\\,d\\Omega^2
`.trim()

const PHOTON_SPHERE = `r_{\\rm ph} = 3M`
const SCHWARZSCHILD_RADIUS = `r_s = \\frac{2GM}{c^2}`
const LIGHT_BENDING = `\\hat{\\alpha} = \\frac{4GM}{bc^2}`

export default function Schwarzschild() {
  return (
    <main className={styles.page}>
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
                <span className="badge badge-phase">Phase 1</span>
                <span className="badge badge-rendering">Build First</span>
              </div>
              <h1 className={`${styles.title} display`}>Schwarzschild Black Hole</h1>
              <p className={styles.subtitle}>
                The simplest solution to Einstein's field equations.
                Perfect spherical symmetry, photon sphere at r = 3M, and the iconic Einstein ring.
              </p>
            </div>

            <div className={styles.stats}>
              <Stat label="Kernel" value="renderSchwarzschild.cu" />
              <Stat label="Symmetry" value="Spherical" />
              <Stat label="Spin" value="a = 0" note="Non-rotating" />
              <Stat label="Integrator" value="RK4" note="First kernel" />
            </div>
          </div>
        </div>
      </header>

      <section className={`${styles.section} container`}>
        <img
          src="/renders/schwarzschild.png"
          alt="Schwarzschild black hole — event horizon shadow, photon ring, and accretion disk rendered on RTX 4090"
          style={{
            width: '100%',
            borderRadius: 'var(--radius-lg)',
            border: '1px solid var(--border)',
            display: 'block',
          }}
        />
        <p style={{ marginTop: 12, fontSize: '0.75rem', fontFamily: 'var(--font-mono)', color: 'var(--text-muted)', letterSpacing: '0.04em' }}>
          RTX 4090 · 1920×1080 · 8.6ms · 2,088,960 photons · RK4 geodesic integrator · 9000K accretion disk
        </p>
      </section>

      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>The Schwarzschild Metric</h2>
        <p className={styles.prose}>
          In 1916, Karl Schwarzschild found the first exact solution to Einstein's field equations —
          the geometry of spacetime outside a spherically symmetric, non-rotating mass. The line element:
        </p>
        <MathBlock math={SCHWARZSCHILD_METRIC} />
        <p className={styles.prose}>
          The term <code>(1 - 2M/r)</code> goes to zero at the Schwarzschild radius, defining the event horizon:
        </p>
        <MathBlock math={SCHWARZSCHILD_RADIUS} />
        <p className={styles.prose}>
          Inside this radius, the roles of time and radial distance swap — <code>r</code> becomes
          timelike and inevitably decreases. Nothing, not even light, escapes.
        </p>
      </section>

      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>The Photon Sphere</h2>
        <p className={styles.prose}>
          At exactly three Schwarzschild radii, gravity and photon momentum balance — light can
          orbit the black hole in an unstable circular orbit:
        </p>
        <MathBlock math={PHOTON_SPHERE} />
        <p className={styles.prose}>
          This is the origin of the bright ring seen in black hole images. Photons just inside this
          radius spiral inward; photons just outside spiral outward after multiple orbits.
        </p>

        <h2 className={styles.sectionTitle} style={{ marginTop: 48 }}>Light Bending Angle</h2>
        <p className={styles.prose}>
          For a photon with impact parameter <code>b</code> (closest approach distance),
          general relativity predicts a deflection angle:
        </p>
        <MathBlock math={LIGHT_BENDING} />
        <p className={styles.prose}>
          This is precisely double the Newtonian prediction — confirmed by Eddington's 1919 solar
          eclipse experiment, making Einstein famous overnight.
        </p>
      </section>

      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>Why Build Schwarzschild First</h2>
        <p className={styles.prose}>
          The Schwarzschild kernel is Aether's Phase 1 because it teaches every foundational CUDA
          concept before the Kerr metric adds spin complexity:
        </p>
        <ul className={styles.list}>
          <li><strong>Thread indexing</strong> — mapping (blockIdx, threadIdx) to pixel (x, y)</li>
          <li><strong>Memory layout</strong> — writing the frame buffer, global vs. register memory</li>
          <li><strong>ODE per thread</strong> — each thread integrates one geodesic independently</li>
          <li><strong>Kernel structure</strong> — entry point, device functions, constant memory</li>
          <li><strong>Termination logic</strong> — early exit when photon hits horizon or escapes</li>
        </ul>
        <p className={styles.prose}>
          A static Schwarzschild render — no animation, no spin, just the photon sphere and
          gravitational lensing — is already portfolio-worthy and proves the entire pipeline
          before Kerr's RK4 complexity is introduced.
        </p>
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
