from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles
from fastapi.responses import FileResponse
from pathlib import Path

app = FastAPI(title="Aether", docs_url=None, redoc_url=None)

DIST = Path(__file__).parent / "web" / "dist"


@app.get("/api/health")
def health():
    return {"status": "ok", "service": "aether"}


@app.get("/api/exhibits")
def exhibits():
    return {
        "exhibits": [
            {"id": "schwarzschild", "name": "Schwarzschild Black Hole", "phase": 1, "status": "rendering"},
            {"id": "kerr", "name": "Kerr Black Hole", "phase": 2, "status": "planned"},
            {"id": "accretion-disk", "name": "Accretion Disk", "phase": 3, "status": "planned"},
            {"id": "nebula", "name": "Emission Nebula", "phase": 5, "status": "planned"},
            {"id": "quantum-orbital", "name": "Hydrogen Orbitals", "phase": 6, "status": "planned"},
            {"id": "supernova", "name": "Type Ia Supernova", "phase": 7, "status": "planned"},
        ]
    }


if DIST.exists():
    app.mount("/assets", StaticFiles(directory=DIST / "assets"), name="assets")

    if (DIST / "renders").exists():
        app.mount("/renders", StaticFiles(directory=DIST / "renders"), name="renders")

@app.get("/{full_path:path}")
async def spa(full_path: str):
    if DIST.exists():
        return FileResponse(DIST / "index.html")
    return {"status": "building", "message": "Web assets not built yet"}
