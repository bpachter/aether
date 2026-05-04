import ExhibitCard, { type ExhibitMeta } from '../components/ExhibitCard'
import styles from './Home.module.css'

const EXHIBITS: ExhibitMeta[] = [
  {
    id: 'schwarzschild',
    slug: 'schwarzschild',
    name: 'Schwarzschild Black Hole',
    domain: 'relativistic',
    phase: 1,
    status: 'live',
    tagline: 'The simplest solution to Einstein\'s field equations. Perfect spherical symmetry, photon sphere at r = 3M, and the iconic Einstein ring.',
  },
  {
    id: 'kerr',
    slug: 'kerr',
    name: 'Kerr Black Hole',
    domain: 'relativistic',
    phase: 2,
    status: 'live',
    tagline: 'A rotating black hole at a=0.9M. Frame dragging, Doppler-shifted disk, asymmetric shadow — 300-frame animation sweeping observer from equatorial to polar.',
  },
  {
    id: 'accretion-disk',
    slug: 'accretion-disk',
    name: 'Kerr Accretion Disk',
    domain: 'relativistic',
    phase: 3,
    status: 'live',
    tagline: 'Near-equatorial close-up at r=30M — the far disk gravitationally lensed over the shadow, Doppler-shifted thermal emission spanning 0.1–3.5× in frequency ratio, and the photon ring at the shadow boundary.',
  },
  {
    id: 'supernova-ia',
    slug: 'supernova-ia',
    name: 'Type Ia Supernova',
    domain: 'stellar',
    phase: 7,
    status: 'planned',
    tagline: 'A white dwarf crossing the Chandrasekhar limit — 1.4 solar masses — and detonating. The standard candle that revealed dark energy.',
  },
  {
    id: 'nebula',
    slug: 'nebula',
    name: 'Emission Nebula',
    domain: 'nebular',
    phase: 5,
    status: 'planned',
    tagline: 'Ionized hydrogen surrounding hot young stars, rendered as volumetric density fields via GPU ray marching.',
  },
  {
    id: 'quantum-orbital',
    slug: 'quantum-orbital',
    name: 'Hydrogen Electron Orbitals',
    domain: 'quantum',
    phase: 6,
    status: 'planned',
    tagline: 'Exact wave function solutions to the Schrödinger equation — visualizing |ψ|² as a 3D probability density on GPU.',
  },
  {
    id: 'quantum-tunneling',
    slug: 'quantum-tunneling',
    name: 'Quantum Tunneling',
    domain: 'quantum',
    phase: 6,
    status: 'planned',
    tagline: 'A wave packet with insufficient classical energy — yet quantum mechanics gives it a nonzero probability of crossing the barrier.',
  },
  {
    id: 'large-scale-structure',
    slug: 'large-scale-structure',
    name: 'Cosmic Web',
    domain: 'cosmological',
    phase: 8,
    status: 'planned',
    tagline: 'Dark matter filaments spanning hundreds of millions of light years — the largest structure in the observable universe.',
  },
]

export default function Home() {
  const live = EXHIBITS.filter(e => e.status === 'live')
  const rendering = EXHIBITS.filter(e => e.status === 'rendering')
  const planned = EXHIBITS.filter(e => e.status === 'planned')

  return (
    <main>
      {/* ── Hero ── */}
      <header className={styles.hero}>
        <div className="container">
          <div className={styles.heroInner}>
            <div className={styles.tag}>
              <span className="mono">RTX 4090 · CUDA · React · FastAPI</span>
            </div>
            <h1 className={`${styles.title} display`}>Aether</h1>
            <p className={styles.subtitle}>
              A GPU-rendered scientific visualization museum.
            </p>
            <p className={styles.body}>
              Physically accurate phenomena from the subatomic to the cosmological — each exhibit
              rendered on an NVIDIA RTX 4090, published as a looping animation, viewable on any device
              with no GPU required.
            </p>
          </div>
        </div>
      </header>

      {/* ── Gallery ── */}
      <section className="section container">
        {live.length > 0 && (
          <div className={styles.group}>
            <div className={styles.groupHeader}>
              <h2 className={styles.groupTitle}>Live</h2>
              <span className="badge badge-live">{live.length} exhibit{live.length !== 1 ? 's' : ''}</span>
            </div>
            <div className={styles.grid}>
              {live.map(e => <ExhibitCard key={e.id} exhibit={e} />)}
            </div>
          </div>
        )}

        {rendering.length > 0 && (
          <div className={styles.group}>
            <div className={styles.groupHeader}>
              <h2 className={styles.groupTitle}>In Progress</h2>
              <span className="badge badge-rendering">{rendering.length} exhibit{rendering.length !== 1 ? 's' : ''}</span>
            </div>
            <div className={styles.grid}>
              {rendering.map(e => <ExhibitCard key={e.id} exhibit={e} />)}
            </div>
          </div>
        )}

        {planned.length > 0 && (
          <div className={styles.group}>
            <div className={styles.groupHeader}>
              <h2 className={styles.groupTitle}>Planned</h2>
              <span className="badge badge-planned">{planned.length} exhibits</span>
            </div>
            <div className={styles.grid}>
              {planned.map(e => <ExhibitCard key={e.id} exhibit={e} />)}
            </div>
          </div>
        )}
      </section>

      {/* ── Footer ── */}
      <footer className={styles.footer}>
        <div className="container">
          <p className="text-muted mono" style={{ fontSize: '0.75rem', letterSpacing: '0.06em' }}>
            Rendered on RTX 4090 · CUDA C++ · React + Vite · FastAPI · Railway
          </p>
          <p className={styles.sagan}>
            "The cosmos is within us. We are made of star-stuff." — Carl Sagan
          </p>
        </div>
      </footer>
    </main>
  )
}
