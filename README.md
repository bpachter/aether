# Aether

A GPU-rendered scientific visualization museum. Physically accurate phenomena from the subatomic to the cosmological — rendered on an NVIDIA RTX 4090, published as looping animations, viewable on any device.

**Live:** [aether.up.railway.app](https://aether.up.railway.app) *(link updates after first deploy)*

---

## Stack

| Layer | Technology |
|-------|-----------|
| Physics Engine | CUDA C++ — compiled kernel per exhibit type |
| Frame Assembly | FFmpeg — PNG sequence → WebM/MP4 loops |
| Frontend | React + Vite + KaTeX |
| Backend | FastAPI (static file serving + health endpoint) |
| Deployment | Railway |
| CI/CD | GitHub Actions |

## Exhibit Roadmap

| Phase | Exhibit | Status |
|-------|---------|--------|
| 1 | Schwarzschild Black Hole | Rendering |
| 2 | Kerr Black Hole | Rendering |
| 3 | Kerr Accretion Disk (full Doppler/redshift) | Planned |
| 4 | React App v1 on Railway | **This** |
| 5 | Emission Nebula (volumetric ray marching) | Planned |
| 6 | Hydrogen Electron Orbitals | Planned |
| 7 | Type Ia Supernova | Planned |
| 8 | Polish + Nsight profiling | Planned |

## Repository Structure

```
aether/
├── cuda/               # CUDA C++ render kernels (local RTX 4090 only)
│   ├── kerr/           # Kerr black hole — RK4 geodesic integrator
│   └── schwarzschild/  # Schwarzschild BH — Phase 1 training kernel
├── pipeline/
│   ├── render.sh       # Launch CUDA binary, manage frame output
│   └── assemble.sh     # PNG sequence → WebM/MP4 via FFmpeg
├── web/                # React + Vite frontend (deployed to Railway)
│   ├── src/
│   │   ├── exhibits/   # One component per exhibit (physics + equations)
│   │   ├── components/ # Shared UI
│   │   └── pages/      # Home, About
│   └── public/
│       └── renders/    # Pre-baked WebM files (committed after render)
├── server.py           # FastAPI — serves web/dist + /api/health
├── railway.toml        # Railway deploy config
└── nixpacks.toml       # Build config (Node.js + Python)
```

## Local Development

```bash
# Frontend
cd web && npm install && npm run dev

# Backend (optional — only needed if testing static file serving)
pip install -r requirements.txt
cd web && npm run build
uvicorn server:app --reload
```

## Render Pipeline (WSL2 + RTX 4090)

See [cuda/README.md](cuda/README.md) for WSL2 setup and build instructions.

```bash
# After building the CUDA binary:
./pipeline/render.sh --exhibit kerr --frames 300 --spin 0.9

# Then commit the WebM and push to deploy:
git add web/public/renders/kerr.webm
git commit -m "add kerr render — frame sequence complete"
git push origin main
```

## Railway Setup

1. Create a new project at [railway.app](https://railway.app)
2. Link this GitHub repository
3. Railway auto-detects `nixpacks.toml` and deploys on push to `main`
4. For GitHub Actions deploys: add `RAILWAY_TOKEN` to repository secrets

---

*Named for luminiferous aether — the beautiful wrong theory that led, through the rigor required to disprove it, to special relativity.*
