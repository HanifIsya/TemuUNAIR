"""
Uji integrasi HTTP layanan AI dengan model ASLI (bukan FakeVision):
  - lifespan memuat YOLO + CLIP + MiniLM,
  - /autofill mengunduh gambar dari host allowlist dan mengembalikan kontrak,
  - /embed mengembalikan 384-dim (teks) dan 512-dim (gambar),
  - token & allowlist ditegakkan.

Jalankan setelah model terunduh:
  python tools/ml_eval/integration_ai_service.py
"""
from __future__ import annotations

import json
import os
import sys
import threading
import time
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("HF_HOME", str(ROOT / ".hf-cache"))
os.environ.setdefault("YOLO_CONFIG_DIR", str(ROOT / ".yolo-cache"))
os.environ.setdefault("AI_TORCH_THREADS", "6")
os.environ["AI_SERVICE_TOKEN"] = "integration-" + "x" * 32
os.environ["AI_ALLOWED_IMAGE_HOSTS"] = "127.0.0.1"
os.environ["AI_ALLOW_HTTP_HOSTS"] = "127.0.0.1,localhost"
sys.path.insert(0, str(ROOT / "ai-service"))

from fastapi.testclient import TestClient
import main

IMAGE_DIR = ROOT / "tools" / "ml_eval" / "data" / "images" / "laptop"
IMAGE = sorted(IMAGE_DIR.glob("*.jpg"))[0]
PORT = 8765
TOKEN = os.environ["AI_SERVICE_TOKEN"]
OUT = ROOT / "tools" / "ml_eval" / "out" / "integration_ai.json"


def serve() -> ThreadingHTTPServer:
    handler = partial(SimpleHTTPRequestHandler, directory=str(IMAGE_DIR))
    httpd = ThreadingHTTPServer(("127.0.0.1", PORT), handler)
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    return httpd


def main_run() -> None:
    httpd = serve()
    results = {"image": IMAGE.name, "checks": []}
    try:
        t0 = time.perf_counter()
        with TestClient(main.app) as client:
            results["startupSeconds"] = round(time.perf_counter() - t0, 1)

            health = client.get("/health")
            results["checks"].append({"name": "health", "status": health.status_code, "body": health.json()})
            assert health.status_code == 200 and health.json()["ready"] is True

            unauth = client.post("/autofill", json={"imageUrl": f"http://127.0.0.1:{PORT}/{IMAGE.name}"})
            results["checks"].append({"name": "autofill tanpa token", "status": unauth.status_code})
            assert unauth.status_code == 401

            bad_host = client.post(
                "/autofill",
                headers={"Authorization": f"Bearer {TOKEN}"},
                json={"imageUrl": f"http://evil.example/{IMAGE.name}"},
            )
            results["checks"].append({"name": "autofill host terlarang", "status": bad_host.status_code})
            assert bad_host.status_code == 422

            t0 = time.perf_counter()
            autofill = client.post(
                "/autofill",
                headers={"Authorization": f"Bearer {TOKEN}"},
                json={"imageUrl": f"http://127.0.0.1:{PORT}/{IMAGE.name}"},
            )
            autofill_seconds = time.perf_counter() - t0
            results["checks"].append({"name": "autofill", "status": autofill.status_code, "body": autofill.json(),
                                      "seconds": round(autofill_seconds, 2)})
            assert autofill.status_code == 200
            body = autofill.json()
            assert body["name"] and 0 <= body["confidence"] <= 1 and body["description"]

            t0 = time.perf_counter()
            embed = client.post(
                "/embed",
                headers={"Authorization": f"Bearer {TOKEN}"},
                json={"text": "Dompet kulit hitam berisi kartu ATM",
                      "imageUrl": f"http://127.0.0.1:{PORT}/{IMAGE.name}"},
            )
            embed_seconds = time.perf_counter() - t0
            results["checks"].append({
                "name": "embed", "status": embed.status_code,
                "textDims": len(embed.json()["textEmbedding"] or []),
                "imageDims": len(embed.json()["imageEmbedding"] or []),
                "model": embed.json()["model"], "seconds": round(embed_seconds, 2),
            })
            assert embed.status_code == 200
            assert len(embed.json()["textEmbedding"]) == 384
            assert len(embed.json()["imageEmbedding"]) == 512

            invalid = client.post("/embed", headers={"Authorization": f"Bearer {TOKEN}"}, json={})
            results["checks"].append({"name": "embed input kosong", "status": invalid.status_code})
            assert invalid.status_code == 422
        results["ok"] = True
    finally:
        httpd.shutdown()
        OUT.parent.mkdir(parents=True, exist_ok=True)
        OUT.write_text(json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(results, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main_run()
