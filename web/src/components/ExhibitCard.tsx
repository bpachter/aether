import { Link } from 'react-router-dom'
import styles from './ExhibitCard.module.css'

export type ExhibitStatus = 'live' | 'rendering' | 'planned'

export interface ExhibitMeta {
  id: string
  slug: string
  name: string
  domain: 'relativistic' | 'stellar' | 'nebular' | 'quantum' | 'cosmological'
  phase: number
  status: ExhibitStatus
  tagline: string
  equation?: string
}

const DOMAIN_COLORS: Record<ExhibitMeta['domain'], string> = {
  relativistic: 'var(--accent-blue)',
  stellar:      'var(--accent-gold)',
  nebular:      'var(--accent-nebula)',
  quantum:      'var(--accent-quantum)',
  cosmological: 'var(--accent-cosmo)',
}

const STATUS_LABELS: Record<ExhibitStatus, string> = {
  live:      'Live',
  rendering: 'Rendering',
  planned:   'Planned',
}

export default function ExhibitCard({ exhibit }: { exhibit: ExhibitMeta }) {
  const color = DOMAIN_COLORS[exhibit.domain]
  const isNavigable = exhibit.status !== 'planned'

  const inner = (
    <div
      className={`${styles.card} ${isNavigable ? styles.clickable : ''}`}
      style={{ '--domain-color': color } as React.CSSProperties}
    >
      <div className={styles.top}>
        <div className={styles.domainDot} />
        <span className={styles.domain}>{exhibit.domain}</span>
        <span className={`badge badge-${exhibit.status} ${styles.badge}`}>
          {STATUS_LABELS[exhibit.status]}
        </span>
      </div>

      <div className={styles.body}>
        <div className={styles.phase}>Phase {exhibit.phase}</div>
        <h3 className={styles.name}>{exhibit.name}</h3>
        <p className={styles.tagline}>{exhibit.tagline}</p>
      </div>

      {isNavigable && (
        <div className={styles.cta}>
          View Exhibit →
        </div>
      )}
    </div>
  )

  return isNavigable
    ? <Link to={`/exhibit/${exhibit.slug}`} style={{ textDecoration: 'none' }}>{inner}</Link>
    : inner
}
