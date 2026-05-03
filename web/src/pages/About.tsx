import styles from './About.module.css'

export default function About() {
  return (
    <main>
      <header className={styles.hero}>
        <div className="container">
          <h1 className={`${styles.title} display`}>About Aether</h1>
        </div>
      </header>

      <div className="container">
        <article className={styles.article}>
          <section className={styles.section}>
            <h2 className={styles.heading}>A beautiful mistake</h2>
            <p>
              Luminiferous aether was the medium 19th-century physicists believed carried light
              through space. The logic was impeccable: waves need a medium. Sound needs air.
              Ocean waves need water. Light waves — they reasoned — must need something.
            </p>
            <p>
              So they named it. Mapped it. Designed experiments to measure humanity's motion
              through it. The Michelson-Morley experiment of 1887 was supposed to confirm it.
            </p>
            <p>
              It found nothing. The aether did not exist.
            </p>
            <p>
              This null result — a beautiful mistake finally confronted — led directly to
              Einstein's special relativity in 1905. The wrong theory, through the rigor
              required to disprove it, revealed a deeper truth the theory could not.
            </p>
            <p>
              This application is named for that. A reminder that the most important results
              often emerge from taking a wrong hypothesis seriously enough to actually test it.
            </p>
          </section>

          <div className="divider" />

          <section className={styles.section}>
            <h2 className={styles.heading}>What this is</h2>
            <p>
              Aether is a GPU-rendered scientific visualization museum. Each exhibit is a
              physically accurate animation of a phenomenon — rendered on an NVIDIA RTX 4090,
              published as a looping WebM, viewable on any device with no GPU required.
            </p>
            <p>
              The renders are pre-baked. There is no live GPU serving requests at runtime.
              Railway serves a static React application and WebM video files. The complexity
              lives in the offline render pipeline, not the deployment.
            </p>
          </section>

          <div className="divider" />

          <section className={styles.section}>
            <h2 className={styles.heading}>The stack</h2>
            <table>
              <thead>
                <tr><th>Layer</th><th>Technology</th><th>Purpose</th></tr>
              </thead>
              <tbody>
                <tr><td>Physics Engine</td><td className="mono">CUDA C++</td><td>RTX 4090 renders each exhibit offline</td></tr>
                <tr><td>Frame Assembly</td><td className="mono">FFmpeg</td><td>PNG sequence → WebM/MP4 seamless loop</td></tr>
                <tr><td>Frontend</td><td className="mono">React + Vite</td><td>Exhibit gallery, KaTeX math, video display</td></tr>
                <tr><td>Math Rendering</td><td className="mono">KaTeX</td><td>LaTeX equations client-side — zero server cost</td></tr>
                <tr><td>Deployment</td><td className="mono">Railway</td><td>Static React build + pre-rendered asset hosting</td></tr>
                <tr><td>CI/CD</td><td className="mono">GitHub Actions</td><td>Auto-deploy to Railway on push to main</td></tr>
              </tbody>
            </table>
          </section>

          <div className="divider" />

          <section className={styles.section}>
            <h2 className={styles.heading}>The naming pantheon</h2>
            <table>
              <thead>
                <tr><th>Name</th><th>Purpose</th></tr>
              </thead>
              <tbody>
                <tr><td>Mithrandir</td><td>Local AI assistant — Ollama running on the RTX 4090</td></tr>
                <tr><td>Orator</td><td>Text-to-speech layer</td></tr>
                <tr><td>Heimdall</td><td>Supply chain observability and scenario simulation</td></tr>
                <tr><td>Avalon</td><td>Options trading platform</td></tr>
                <tr><td>Chronos</td><td>LLM release timeline tracker</td></tr>
                <tr><td>Aether</td><td>GPU-rendered scientific visualization museum</td></tr>
              </tbody>
            </table>
          </section>

          <div className="divider" />

          <blockquote className={styles.quote}>
            <p>"The cosmos is within us. We are made of star-stuff. We are a way for the cosmos to know itself."</p>
            <footer>— Carl Sagan</footer>
          </blockquote>
        </article>
      </div>
    </main>
  )
}
