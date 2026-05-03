import { Link, useLocation } from 'react-router-dom'
import styles from './NavBar.module.css'

export default function NavBar() {
  const { pathname } = useLocation()

  return (
    <nav className={styles.nav}>
      <div className={styles.inner}>
        <Link to="/" className={styles.logo}>
          <span className={styles.logoGlyph}>⬡</span>
          <span className={styles.logoText}>AETHER</span>
        </Link>

        <div className={styles.links}>
          <Link to="/" className={`${styles.link} ${pathname === '/' ? styles.active : ''}`}>
            Observatory
          </Link>
          <Link to="/about" className={`${styles.link} ${pathname === '/about' ? styles.active : ''}`}>
            About
          </Link>
          <a
            href="https://github.com/bpachter/aether"
            target="_blank"
            rel="noopener noreferrer"
            className={styles.link}
          >
            GitHub
          </a>
        </div>
      </div>
    </nav>
  )
}
