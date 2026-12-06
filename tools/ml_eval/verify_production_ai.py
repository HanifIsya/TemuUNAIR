"""Verify the current production pipeline with cached real models; never overwrite baselines.

Run from the repository root: .venv-eval/Scripts/python.exe tools/ml_eval/verify_production_ai.py
These are COCO development fixtures, NOT held-out campus/user accuracy.
"""
from __future__ import annotations

import json
import os
from pathlib import Path
import sys
import threading
import time
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools/ml_eval/out/production_ai_results.json"
os.environ.setdefault("HF_HOME", str(ROOT / ".hf-cache"))
os.environ.setdefault("YOLO_CONFIG_DIR", str(ROOT / ".yolo-cache"))
os.environ.setdefault("AI_YOLO_MODEL", str(ROOT / "ai-service/yolov8n.pt"))
os.environ.setdefault("AI_TORCH_THREADS", "6")
os.environ["AI_SERVICE_TOKEN"] = "local-regression-" + "x" * 40
os.environ["AI_ALLOWED_IMAGE_HOSTS"] = "127.0.0.1"
os.environ["AI_ALLOW_HTTP_HOSTS"] = "127.0.0.1"
os.environ.pop("AI_SKIP_MODEL_LOAD", None)
sys.path.insert(0, str(ROOT / "ai-service"))

from fastapi.testclient import TestClient
from PIL import Image, ImageOps
import main

FAMILIES = {"Botol minum": {"Botol minum", "Tumbler"}, "Buku": {"Buku", "Buku catatan"}}
MANUAL_COLOR = {
    351810: "abu-abu", 163117: "hitam", 1268: "cokelat", 11699: "hitam", 23023: "abu-abu",
    34139: "cokelat", 84650: "hitam", 112626: "abu-abu", 114049: "merah", 115245: "hitam",
    127660: "merah", 172617: "hijau", 233370: "hitam",
}


def run():
    OUT.parent.mkdir(parents=True, exist_ok=True)
    manifest = json.loads((ROOT / "tools/ml_eval/data/image_manifest.json").read_text(encoding="utf-8"))
    images = manifest["images"]
    httpd = ThreadingHTTPServer(("127.0.0.1", 0), partial(SimpleHTTPRequestHandler, directory=str(ROOT)))
    threading.Thread(target=httpd.serve_forever, daemon=True).start()
    result = {
        "ok": False, "caveat": "COCO development set; selective precision must be reported with coverage.",
        "colorSuggestionsEnabled": os.getenv("AI_SUGGEST_COLOR", "false"), "rows": [],
    }
    try:
        started = time.perf_counter()
        with TestClient(main.app) as client:
            result["startupSeconds"] = round(time.perf_counter() - started, 2)
            assert client.get("/health").json()["ready"] is True
            headers = {"Authorization": f"Bearer {os.environ['AI_SERVICE_TOKEN']}"}
            image_url = f"http://127.0.0.1:{httpd.server_port}/tools/ml_eval/data/images/backpack/000000163117.jpg"
            assert client.post("/autofill", json={"imageUrl": image_url}).status_code == 401
            assert client.post("/autofill", headers=headers, json={"imageUrl": "https://attacker.example/photo.jpg"}).status_code == 422
            response = client.post("/autofill", headers=headers, json={"imageUrl": image_url})
            assert response.status_code == 200
            result["httpAutofill"] = response.json()
            response = client.post("/embed", headers=headers, json={"text": "Dompet kulit hitam", "imageUrl": image_url})
            assert response.status_code == 200
            embedding = response.json()
            assert len(embedding["textEmbedding"]) == 384 and len(embedding["imageEmbedding"]) == 512
            result["embeddingDimensions"] = [384, 512]
            vision = main.app.state.vision
            for record in images:
                with Image.open(ROOT / record["localPath"]) as source:
                    image = ImageOps.exif_transpose(source).convert("RGB")
                    image.thumbnail((1024, 1024))
                started = time.perf_counter()
                prediction = vision.autofill(image)
                accepted = prediction["name"] is not None
                correct = prediction["name"] in FAMILIES.get(record["appItem"], {record["appItem"]})
                result["rows"].append({
                    "id": record["id"], "expected": record["appItem"], "accepted": accepted,
                    "correct": correct, "prediction": prediction,
                    "manualColor": MANUAL_COLOR.get(record["id"]),
                    "durationMs": round((time.perf_counter() - started) * 1000),
                })
            rows = result["rows"]
            accepted = [r for r in rows if r["accepted"]]
            labeled = [r for r in rows if r["manualColor"]]
            colors = [r for r in labeled if r["correct"] and r["prediction"]["color"]]
            result["summary"] = {
                "images": len(rows), "accepted": len(accepted), "abstained": len(rows) - len(accepted),
                "coverage": len(accepted) / len(rows),
                "correct": sum(r["correct"] for r in rows),
                "effectiveTop1": sum(r["correct"] for r in rows) / len(rows),
                "selectivePrecision": sum(r["correct"] for r in accepted) / len(accepted) if accepted else None,
                "manualColorLabels": len(labeled), "correctItemColorSuggestions": len(colors),
                "correctColorSuggestions": sum(r["prediction"]["color"] == r["manualColor"] for r in colors),
                "colorSelectivePrecision": sum(r["prediction"]["color"] == r["manualColor"] for r in colors) / len(colors) if colors else None,
            }
            result["ok"] = True
    finally:
        httpd.shutdown()
        httpd.server_close()
        OUT.write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({k: v for k, v in result.items() if k != "rows"}, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    run()
