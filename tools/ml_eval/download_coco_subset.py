"""
Mengunduh subset COCO val2017 yang relevan dengan katalog TemuUNAIR.

Kriteria:
  - objek target adalah anotasi terbesar (selain person) pada gambar,
  - luas bbox target >= 12% luas gambar,
  - sisi bbox >= 48 px,
  - maksimum 14 gambar per kelas.

Output: data/images/<class>/<id>.jpg + data/image_manifest.json
"""
from __future__ import annotations

import json
import os
import urllib.request
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "tools" / "ml_eval" / "data"
IMG_DIR = DATA_DIR / "images"
CACHE = ROOT / ".data" / "coco"
ANN_ZIP = CACHE / "annotations_trainval2017.zip"
ANN_JSON = CACHE / "annotations" / "instances_val2017.json"

# nama kelas COCO -> nama item di katalog AI (main.py ITEMS)
MAPPING = {
    "backpack": "Tas ransel",
    "handbag": "Tas tangan",
    "suitcase": "Koper",
    "umbrella": "Payung",
    "bottle": "Botol minum",
    "laptop": "Laptop",
    "mouse": "Mouse",
    "remote": "Remote control",
    "keyboard": "Keyboard",
    "cell phone": "Ponsel",
    "book": "Buku",
    "teddy bear": "Boneka",
}
MAX_PER_CLASS = 14
MIN_AREA_RATIO = 0.12
MIN_SIDE = 48


def download(url: str, dest: Path) -> None:
    if dest.exists() and dest.stat().st_size > 0:
        return
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    print(f"  mengunduh {url} -> {dest.name}", flush=True)
    with urllib.request.urlopen(url, timeout=60) as r, tmp.open("wb") as f:
        total = int(r.headers.get("Content-Length") or 0)
        done = 0
        while True:
            chunk = r.read(1024 * 256)
            if not chunk:
                break
            f.write(chunk)
            done += len(chunk)
            if total and done % (1024 * 1024 * 20) < 1024 * 256:
                print(f"    {done / 1e6:.1f}/{total / 1e6:.1f} MB", flush=True)
    tmp.replace(dest)


def ensure_annotations() -> dict:
    if not ANN_JSON.exists():
        download("http://images.cocodataset.org/annotations/annotations_trainval2017.zip", ANN_ZIP)
        with zipfile.ZipFile(ANN_ZIP) as z:
            z.extract("annotations/instances_val2017.json", CACHE)
    return json.loads(ANN_JSON.read_text(encoding="utf-8"))


def main() -> None:
    coco = ensure_annotations()
    categories = {c["id"]: c["name"] for c in coco["categories"]}
    images = {i["id"]: i for i in coco["images"]}
    by_image: dict[int, list[dict]] = {}
    for a in coco["annotations"]:
        if a.get("iscrowd"):
            continue
        by_image.setdefault(a["image_id"], []).append(a)

    selected: dict[str, list[dict]] = {name: [] for name in MAPPING}
    used: set[int] = set()

    def add_candidate(img_id: int, ann: dict, cat_name: str, area_ratio: float) -> None:
        info = images[img_id]
        x, y, w, h = ann["bbox"]
        selected[cat_name].append({
            "id": img_id,
            "file_name": info["file_name"],
            "width": info["width"],
            "height": info["height"],
            "cocoCategory": cat_name,
            "appItem": MAPPING[cat_name],
            "bbox": [round(x, 1), round(y, 1), round(w, 1), round(h, 1)],
            "areaRatio": round(area_ratio, 4),
        })
        used.add(img_id)

    # Iterasi deterministik: id gambar menaik.
    for img_id in sorted(by_image):
        info = images[img_id]
        anns = [a for a in by_image[img_id] if categories.get(a["category_id"]) != "person"]
        if not anns:
            continue
        largest = max(anns, key=lambda a: a["bbox"][2] * a["bbox"][3])
        cat_name = categories.get(largest["category_id"])
        if cat_name not in selected or len(selected[cat_name]) >= MAX_PER_CLASS:
            continue
        x, y, w, h = largest["bbox"]
        if w < MIN_SIDE or h < MIN_SIDE:
            continue
        ratio = (w * h) / (info["width"] * info["height"])
        if ratio < MIN_AREA_RATIO:
            continue
        add_candidate(img_id, largest, cat_name, ratio)
        if all(len(v) >= MAX_PER_CLASS for v in selected.values()):
            break

    # Pass kedua (lebih longgar) untuk kelas yang belum cukup gambar.
    for img_id in sorted(by_image):
        if img_id in used:
            continue
        info = images[img_id]
        anns = [a for a in by_image[img_id] if categories.get(a["category_id"]) != "person"]
        if not anns:
            continue
        largest = max(anns, key=lambda a: a["bbox"][2] * a["bbox"][3])
        largest_area = largest["bbox"][2] * largest["bbox"][3]
        targets = [a for a in anns if categories.get(a["category_id"]) in selected]
        if not targets:
            continue
        target = max(targets, key=lambda a: a["bbox"][2] * a["bbox"][3])
        cat_name = categories[target["category_id"]]
        if len(selected[cat_name]) >= 10:
            continue
        x, y, w, h = target["bbox"]
        if w < 32 or h < 32:
            continue
        ratio = (w * h) / (info["width"] * info["height"])
        if ratio < 0.05 or (w * h) < 0.35 * largest_area:
            continue
        add_candidate(img_id, target, cat_name, ratio)
        if all(len(v) >= 10 for v in selected.values()):
            break

    entries = []
    for cat_name, rows in selected.items():
        slug = cat_name.replace(" ", "_")
        out_dir = IMG_DIR / slug
        out_dir.mkdir(parents=True, exist_ok=True)
        for row in rows:
            dest = out_dir / row["file_name"]
            download(f"http://images.cocodataset.org/val2017/{row['file_name']}", dest)
            row["localPath"] = str(dest.relative_to(ROOT)).replace("\\", "/")
            row["classSlug"] = slug
            entries.append(row)
        print(f"{cat_name}: {len(rows)} gambar", flush=True)

    manifest = {
        "source": "COCO val2017 (http://cocodataset.org)",
        "mapping": MAPPING,
        "criteria": {
            "largestNonPersonObject": True,
            "minAreaRatio": MIN_AREA_RATIO,
            "minSidePx": MIN_SIDE,
            "maxPerClass": MAX_PER_CLASS,
        },
        "classes": {k: len(v) for k, v in selected.items()},
        "images": entries,
    }
    (DATA_DIR / "image_manifest.json").write_text(json.dumps(manifest, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps(manifest["classes"], indent=2))


if __name__ == "__main__":
    main()
