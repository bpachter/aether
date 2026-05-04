import MathBlock from '../components/MathBlock'
import styles from './Exhibit.module.css'

const NOVIKOV_THORNE = `T(r) \\propto \\left(\\frac{r_{\\rm isco}}{r}\\right)^{3/4} \\left(1 - \\sqrt{\\frac{r_{\\rm isco}}{r}}\\right)^{1/4}`
const KEPLERIAN = `\\Omega = \\frac{\\sqrt{M}}{r^{3/2} + a\\sqrt{M}}`
const ISCO_KERR = `r_{\\rm isco} = 2.321\\,M \\quad (a = 0.9M) \\qquad r_{\\rm isco} = 6M \\quad (a = 0)`
const FREQ_RATIO = `\\text{ratio} = \\frac{E - \\Omega L}{E} \\cdot \\frac{1}{\\sqrt{r^2 \\Delta / A_{\\rm eq}}}`

export default function AccretionDisk() {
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
                <span className="badge badge-phase">Phase 3</span>
                <span className="badge badge-live">Live</span>
              </div>
              <h1 className={`${styles.title} display`}>Kerr Accretion Disk</h1>
              <p className={styles.subtitle}>
                A near-equatorial close-up — Doppler-shifted thermal emission,
                gravitational lensing of the far disk, and the photon ring at the
                shadow boundary.
              </p>
            </div>

            <div className={styles.stats}>
              <Stat label="Observer" value="r = 30M" note="3× closer than Phase 2" />
              <Stat label="Inclination" value="87° → 74°" note="Near-equatorial sweep" />
              <Stat label="Spin" value="a = 0.9M" note="Highly rotating" />
              <Stat label="ISCO" value="r = 2.321M" note="Inner disk edge" />
              <Stat label="Disk temp" value="8500 K" note="Peak at ISCO" />
              <Stat label="Render time" value="~17ms" note="RTX 4090 avg" />
            </div>
          </div>
        </div>
      </header>

      {/* ── Animation ── */}
      <section className={`${styles.section} container`}>
        <video
          src="/renders/accretion-disk.webm"
          autoPlay
          loop
          muted
          playsInline
          poster="/renders/accretion-disk.png"
          style={{
            width: '100%',
            borderRadius: 'var(--radius-lg)',
            border: '1px solid var(--border)',
            display: 'block',
          }}
        />
        <p style={{ marginTop: 12, fontSize: '0.75rem', fontFamily: 'var(--font-mono)', color: 'var(--text-muted)', letterSpacing: '0.04em' }}>
          RTX 4090 · 1920×1080 · ~17ms/frame · 240 frames · 1.6MB WebM · a=0.9M · θ 87°→74°→87° · close observer r=30M
        </p>
      </section>

      {/* ── Why close and near-equatorial ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>The Near-Equatorial View</h2>
        <p className={styles.prose}>
          Phase 2 showed the black hole from 100M at a sweeping 80°→15° inclination — wide angle,
          shadow-focused. Phase 3 moves the observer to <strong>30M</strong> and holds near the
          equatorial plane (87°→74°). These are the same Kerr geodesics; what changes is what they
          reveal.
        </p>
        <p className={styles.prose}>
          Near 90° inclination, the observer is nearly <em>in</em> the disk plane. The front disk
          extends across the frame as a bright horizontal band. The back disk — behind the black hole
          — is gravitationally lensed over the top of the shadow and appears as a luminous arc above
          it. This is the topology Christopher Nolan's visual effects team rendered for Gargantua in
          <em> Interstellar</em>.
        </p>
        <p className={styles.prose}>
          As the observer tilts from 87° to 74°, the lensed arc separates more clearly from the
          shadow. The shadow boundary sharpens. The photon ring — a bright thin ring at the edge of
          the shadow, formed by photons that nearly orbit the black hole — becomes visible.
        </p>
      </section>

      {/* ── Disk temperature ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>Novikov-Thorne Temperature Profile</h2>
        <p className={styles.prose}>
          The disk is not uniformly lit. Gas loses angular momentum as it spirals inward,
          releasing gravitational potential energy as heat. The Novikov-Thorne model gives
          the radiated flux — and therefore temperature — as a function of radius:
        </p>
        <MathBlock math={NOVIKOV_THORNE} />
        <p className={styles.prose}>
          This profile peaks at <strong>r ≈ 1.36 r<sub>isco</sub></strong> and falls as
          r<sup>−3/4</sup> at large radii. Material at the ISCO is hottest, glowing blue-white
          at 8500K in this render. Material at the disk's outer edge (18M) has cooled
          significantly, emitting warm orange-red.
        </p>
        <p className={styles.prose}>
          The Novikov-Thorne model also predicts zero emission inside the ISCO — gas inside that
          radius is in free-fall with no time to radiate. In the render, the inner disk edge at
          2.321M is where the bright material abruptly terminates, replaced by the dark shadow of
          the event horizon at 1.436M.
        </p>

        <div className={styles.varTable}>
          <table>
            <thead>
              <tr><th>Radius</th><th>Novikov-Thorne Temperature</th><th>Blackbody Color</th></tr>
            </thead>
            <tbody>
              <tr><td>2.321M (ISCO)</td><td>8500 K</td><td>Bright yellow-white</td></tr>
              <tr><td>3.5M</td><td>~7200 K</td><td>Warm white</td></tr>
              <tr><td>6M</td><td>~5500 K</td><td>Solar yellow</td></tr>
              <tr><td>10M</td><td>~3800 K</td><td>Orange</td></tr>
              <tr><td>18M (outer edge)</td><td>~2400 K</td><td>Deep orange-red</td></tr>
            </tbody>
          </table>
        </div>
      </section>

      {/* ── Doppler + gravitational redshift ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>Relativistic Coloring</h2>
        <p className={styles.prose}>
          Temperature alone doesn't produce the asymmetric brightness. Two relativistic
          effects combine to shift the observed frequency — and therefore temperature and
          brightness — for every pixel independently:
        </p>

        <h3 className={styles.subsectionTitle}>Orbital Doppler Shift</h3>
        <p className={styles.prose}>
          Disk gas orbits at the prograde Keplerian angular velocity:
        </p>
        <MathBlock math={KEPLERIAN} />
        <p className={styles.prose}>
          Material on the approaching side (left in the render) blue-shifts. Material on
          the receding side red-shifts. The combined frequency ratio for a photon with
          conserved quantities (E, L) striking the disk at radius r is:
        </p>
        <MathBlock math={FREQ_RATIO} />
        <p className={styles.prose}>
          where A<sub>eq</sub> = (r²+a²)² − Δa² is the Kerr potential evaluated at the
          equator. At a=0.9M, this ratio spans roughly <strong>0.1 to 3.5</strong> across
          the disk. The specific intensity scales as ν³, so the brightness asymmetry is
          even more extreme than the temperature asymmetry:
          (3.5/0.1)³ ≈ 42,000× brighter on the approaching side.
        </p>

        <h3 className={styles.subsectionTitle}>Gravitational Redshift</h3>
        <p className={styles.prose}>
          Photons climbing out of the black hole's gravity well lose energy proportional
          to √(r²Δ/A) — the time-dilation factor for a circular equatorial orbit. Near
          the ISCO, this factor is small: photons are heavily redshifted regardless of
          orbital direction. This creates the characteristic bright crescent asymmetry
          where only the approaching inner disk escapes the gravitational well with
          sufficient energy to appear blue-white.
        </p>
      </section>

      {/* ── ISCO physics ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>Why the ISCO Matters</h2>
        <p className={styles.prose}>
          The innermost stable circular orbit (ISCO) is a consequence of Kerr geometry —
          there is no stable circular orbit inside it. Gas that crosses the ISCO spirals
          rapidly into the event horizon. This makes the ISCO the physical inner edge of
          the accretion disk and one of the most important observables for measuring
          black hole spin.
        </p>
        <MathBlock math={ISCO_KERR} />
        <p className={styles.prose}>
          A non-rotating Schwarzschild black hole (a=0) has an ISCO at 6M. As spin
          increases toward a=M, the prograde ISCO shrinks toward M — the horizon itself.
          At a=0.9M, the ISCO is at 2.321M: significantly smaller than Schwarzschild,
          allowing disk material to orbit much closer, releasing more energy, and producing
          a hotter, brighter inner disk. This is why rapidly spinning black holes are
          more luminous accretors.
        </p>
      </section>

      {/* ── Photon ring ── */}
      <section className={`${styles.section} container`}>
        <h2 className={styles.sectionTitle}>The Photon Ring</h2>
        <p className={styles.prose}>
          At the edge of the shadow, photons that nearly orbit the black hole before
          escaping form the <strong>photon ring</strong> — a bright thin ring that
          encircles the shadow in every black hole image. Each half-orbit adds a new
          image of the disk, exponentially demagnified and shifted in time. The photon
          ring is a universal feature of black hole spacetimes, independent of the
          accretion disk model.
        </p>
        <p className={styles.prose}>
          In the Phase 3 render, the photon ring is visible as the bright thin crescent
          just outside the shadow boundary. It is brightest on the approaching (left) side
          due to the same Doppler amplification that brightens the disk.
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
