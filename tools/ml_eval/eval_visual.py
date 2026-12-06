"""
Evaluasi YOLOv8n + CLIP ViT-B/32 persis seperti pipeline produksi (ai-service/main.py).

Mengukur:
  1. Autofill top-1/top-3 nama item (crop YOLO vs gambar penuh).
  2. Kualitas crop YOLO (deteksi & IoU terhadap bbox COCO).
  3. Kemiripan gambar-gambar CLIP (same-class vs different-class), AUC, threshold.
  4. Retrieval gambar (leave-one-out & gallery satu referensi per kelas).
  5. Warna: prediksi + contact sheet untuk pelabelan manual.

Output: tools/ml_eval/out/visual_results.json, color_contact_sheet.jpg/.json
"""
from __future__ import annotations

import json
import math
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
os.environ.setdefault("HF_HOME", str(ROOT / ".hf-cache"))
os.environ.setdefault("YOLO_CONFIG_DIR", str(ROOT / ".yolo-cache"))
os.environ.setdefault("AI_TORCH_THREADS", "6")
sys.path.insert(0, str(ROOT / "ai-service"))

import numpy as np
from PIL import Image, ImageDraw, ImageFont

DATA = json.loads((ROOT / "tools" / "ml_eval" / "data" / "image_manifest.json").read_text(encoding="utf-8"))
OUT = ROOT / "tools" / "ml_eval" / "out"
OUT.mkdir(parents=True, exist_ok=True)

FAMILIES = {
    "Botol minum": {"Botol minum", "Tumbler"},
    "Buku": {"Buku", "Buku catatan"},
}
# Gambar "mouse" hanya 1 → tetap dievaluasi tapi ditandai n=1.
MIN_PER_CLASS = 2


def avg(values):
    return float(sum(values) / len(values)) if values else 0.0


def iou(a, b):
    ax, ay, aw, ah = a
    bx, by, bw, bh = b
    x1, y1 = max(ax, bx), max(ay, by)
    x2, y2 = min(ax + aw, bx + bw), min(ay + ah, by + bh)
    inter = max(0.0, x2 - x1) * max(0.0, y2 - y1)
    union = aw * ah + bw * bh - inter
    return inter / union if union > 0 else 0.0


def auc(pos, neg):
    wins = 0.0
    for p in pos:
        for n in neg:
            wins += 1.0 if p > n else 0.5 if p == n else 0.0
    return wins / (len(pos) * len(neg)) if pos and neg else 0.0


def best_threshold(pairs, labels):
    scores = sorted({p for p in pairs})
    candidates = [scores[0] - 1e-6] + [(a + b) / 2 for a, b in zip(scores, scores[1:])] + [scores[-1] + 1e-6]
    best = None
    for t in candidates:
        tp = sum(1 for s, y in zip(pairs, labels) if y == 1 and s >= t)
        fp = sum(1 for s, y in zip(pairs, labels) if y == 0 and s >= t)
        fn = sum(1 for s, y in zip(pairs, labels) if y == 1 and s < t)
        tn = sum(1 for s, y in zip(pairs, labels) if y == 0 and s < t)
        acc = (tp + tn) / len(pairs)
        prec = tp / (tp + fp) if tp + fp else 0.0
        rec = tp / (tp + fn) if tp + fn else 0.0
        f1 = 2 * prec * rec / (prec + rec) if prec + rec else 0.0
        row = {"threshold": round(t, 4), "accuracy": acc, "precision": prec, "recall": rec, "f1": f1,
               "tpr": rec, "fpr": fp / (fp + tn) if fp + tn else 0.0}
        if best is None or (acc, f1) > (best["accuracy"], best["f1"]):
            best = row
    return best


def equal_error_rate(pairs, labels):
    """Ambang dengan |FPR-FNR| minimum; EER = rata-rata FPR/FNR di titik itu."""
    scores = sorted({p for p in pairs})
    candidates = [scores[0] - 1e-6] + [(a + b) / 2 for a, b in zip(scores, scores[1:])] + [scores[-1] + 1e-6]
    npos = sum(1 for y in labels if y == 1)
    nneg = len(labels) - npos
    best = None
    for t in candidates:
        fnr = sum(1 for s, y in zip(pairs, labels) if y == 1 and s < t) / npos
        fpr = sum(1 for s, y in zip(pairs, labels) if y == 0 and s >= t) / nneg
        gap = abs(fpr - fnr)
        if best is None or gap < best[0]:
            best = (gap, t, fpr, fnr)
    return {"threshold": round(best[1], 4), "fpr": round(best[2], 4), "fnr": round(best[3], 4),
            "eer": round((best[2] + best[3]) / 2, 4)}


def yolo_crop(vision, image):
    """Replika VisionModel._crop_object, sekaligus mengembalikan box & skor YOLO."""
    result = vision.detector.predict(image, imgsz=640, conf=0.15, verbose=False)[0]
    boxes = result.boxes
    if boxes is None or len(boxes) == 0:
        return image, None, 0, []
    candidates = []
    detections = []
    for box in boxes:
        class_id = int(box.cls[0].item())
        label = str(result.names.get(class_id, "")).lower()
        x1, y1, x2, y2 = (int(v) for v in box.xyxy[0].tolist())
        detections.append({"label": label, "conf": round(float(box.conf[0].item()), 3), "box": [x1, y1, x2, y2]})
        if label == "person":
            continue
        area = max(0, x2 - x1) * max(0, y2 - y1)
        confidence = float(box.conf[0].item())
        candidates.append((confidence * (area / max(1, image.width * image.height)) ** 0.5, x1, y1, x2, y2))
    if not candidates:
        return image, None, len(detections), detections
    _, x1, y1, x2, y2 = max(candidates)
    pad_x, pad_y = int((x2 - x1) * 0.08), int((y2 - y1) * 0.08)
    crop = image.crop((max(0, x1 - pad_x), max(0, y1 - pad_y), min(image.width, x2 + pad_x), min(image.height, y2 + pad_y)))
    return crop, [x1, y1, x2 - x1, y2 - y1], len(detections), detections


def topk(probs, names, k=3):
    order = np.argsort(-probs)[:k]
    return [(names[i], float(probs[i])) for i in order]


def main() -> None:
    import torch
    from main import COLORS, ITEMS, VisionModel

    t0 = time.perf_counter()
    vision = VisionModel()
    load_seconds = time.perf_counter() - t0
    item_names = [n for _, n, _ in ITEMS]
    color_names = [n for _, n in COLORS]

    rows = []
    embeddings = {}
    crops_for_sheet = []
    t0 = time.perf_counter()
    for entry in DATA["images"]:
        path = ROOT / entry["localPath"]
        image = Image.open(path).convert("RGB")
        image.thumbnail((1024, 1024))
        gt = entry["appItem"]
        bbox = entry["bbox"]
        # bbox COCO asli mengacu ke ukuran asli; thumbnail mengubah skala.
        scale_x = image.width / entry["width"]
        scale_y = image.height / entry["height"]
        bbox_scaled = [bbox[0] * scale_x, bbox[1] * scale_y, bbox[2] * scale_x, bbox[3] * scale_y]

        crop, box, n_det, detections = yolo_crop(vision, image)

        with vision.lock, torch.inference_mode():
            full_feat = vision._image_features(image)
            crop_feat = vision._image_features(crop)
            item_logits_full = (full_feat @ vision.item_features.T) * vision.scale
            item_logits_crop = (crop_feat @ vision.item_features.T) * vision.scale
            item_probs_full = torch.softmax(item_logits_full[0], dim=0).cpu().numpy()
            item_probs_crop = torch.softmax(item_logits_crop[0], dim=0).cpu().numpy()
            color_logits_crop = (crop_feat @ vision.color_features.T) * vision.scale
            color_probs_crop = torch.softmax(color_logits_crop[0], dim=0).cpu().numpy()
            color_logits_full = (full_feat @ vision.color_features.T) * vision.scale
            color_probs_full = torch.softmax(color_logits_full[0], dim=0).cpu().numpy()

        crop_top = topk(item_probs_crop, item_names, 3)
        full_top = topk(item_probs_full, item_names, 3)
        color_top = topk(color_probs_crop, color_names, 3)
        color_full_top = topk(color_probs_full, color_names, 3)

        family = FAMILIES.get(gt, {gt})
        row = {
            "id": str(entry["id"]),
            "path": entry["localPath"],
            "coco": entry["cocoCategory"],
            "gt": gt,
            "nDetections": n_det,
            "yoloLabels": [d["label"] for d in detections[:5]],
            "cropChanged": crop.size != image.size,
            "cropTop1": crop_top[0][0],
            "cropTop3": [x[0] for x in crop_top],
            "cropTop1Correct": crop_top[0][0] == gt,
            "cropTop1FamilyCorrect": crop_top[0][0] in family,
            "cropTop3Correct": any(x[0] == gt for x in crop_top),
            "cropTop3FamilyCorrect": any(x[0] in family for x in crop_top),
            "cropConfidence": crop_top[0][1],
            "fullTop1": full_top[0][0],
            "fullTop3": [x[0] for x in full_top],
            "fullTop1Correct": full_top[0][0] == gt,
            "fullTop1FamilyCorrect": full_top[0][0] in family,
            "fullTop3Correct": any(x[0] == gt for x in full_top),
            "fullConfidence": full_top[0][1],
            "colorTop1": color_top[0][0],
            "colorTop1Prob": color_top[0][1],
            "colorTop3": [x[0] for x in color_top],
            "colorFullTop1": color_full_top[0][0],
            "colorFullTop1Prob": color_full_top[0][1],
            "iou": round(iou(box, bbox_scaled), 3) if box else 0.0,
            "cropSize": [crop.width, crop.height],
        }
        rows.append(row)
        embeddings[row["id"]] = {
            "crop": crop_feat[0].cpu().numpy(),
            "full": full_feat[0].cpu().numpy(),
            "gt": gt,
        }
        if len(crops_for_sheet) < 32:
            crops_for_sheet.append((row["id"], crop.copy()))

    elapsed = time.perf_counter() - t0

    classes = sorted({r["gt"] for r in rows})
    per_class = {}
    for c in classes:
        subset = [r for r in rows if r["gt"] == c]
        per_class[c] = {
            "n": len(subset),
            "top1": avg([1.0 if r["cropTop1Correct"] else 0.0 for r in subset]),
            "top1Family": avg([1.0 if r["cropTop1FamilyCorrect"] else 0.0 for r in subset]),
            "top3": avg([1.0 if r["cropTop3Correct"] else 0.0 for r in subset]),
            "top1Predictions": {},
        }
        for r in subset:
            per_class[c]["top1Predictions"][r["cropTop1"]] = per_class[c]["top1Predictions"].get(r["cropTop1"], 0) + 1

    # Precision/recall/F1 makro (top-1, strict).
    f1s, precisions, recalls = [], [], []
    for c in classes:
        tp = sum(1 for r in rows if r["gt"] == c and r["cropTop1"] == c)
        fp = sum(1 for r in rows if r["gt"] != c and r["cropTop1"] == c)
        fn = sum(1 for r in rows if r["gt"] == c and r["cropTop1"] != c)
        p = tp / (tp + fp) if tp + fp else 0.0
        rec = tp / (tp + fn) if tp + fn else 0.0
        f1 = 2 * p * rec / (p + rec) if p + rec else 0.0
        precisions.append(p)
        recalls.append(rec)
        f1s.append(f1)

    correct_confs = [r["cropConfidence"] for r in rows if r["cropTop1Correct"]]
    wrong_confs = [r["cropConfidence"] for r in rows if not r["cropTop1Correct"]]

    # Kemiripan gambar (CLIP): positive = kelas sama, negative = kelas beda.
    ids = [r["id"] for r in rows]
    mat_crop = np.array([embeddings[i]["crop"] for i in ids])
    sim_crop = mat_crop @ mat_crop.T
    pos, neg, pair_scores, pair_labels = [], [], [], []
    for i in range(len(ids)):
        for j in range(i + 1, len(ids)):
            s = float(sim_crop[i, j])
            same = embeddings[ids[i]]["gt"] == embeddings[ids[j]]["gt"]
            (pos if same else neg).append(s)
            pair_scores.append(s)
            pair_labels.append(1 if same else 0)

    # Leave-one-out retrieval.
    loo_top1, loo_top3, loo_rr = [], [], []
    for i, rid in enumerate(ids):
        sims = sim_crop[i].copy()
        sims[i] = -1
        order = np.argsort(-sims)
        labels = [embeddings[ids[j]]["gt"] for j in order]
        gt = embeddings[rid]["gt"]
        loo_top1.append(1.0 if labels[0] == gt else 0.0)
        loo_top3.append(1.0 if gt in labels[:3] else 0.0)
        rank = next((k + 1 for k, lab in enumerate(labels) if lab == gt), None)
        loo_rr.append(1.0 / rank if rank else 0.0)

    # Gallery: satu referensi per kelas (gambar pertama), sisanya query.
    ref = {}
    for r in rows:
        ref.setdefault(r["gt"], r["id"])
    gal_ids = list(ref.values())
    gal_emb = np.array([embeddings[i]["crop"] for i in gal_ids])
    gal_labels = [embeddings[i]["gt"] for i in gal_ids]
    gal_top1, gal_top3, gal_rr = [], [], []
    for r in rows:
        if r["id"] in gal_ids:
            continue
        sims = gal_emb @ embeddings[r["id"]]["crop"]
        order = np.argsort(-sims)
        labels = [gal_labels[j] for j in order]
        gal_top1.append(1.0 if labels[0] == r["gt"] else 0.0)
        gal_top3.append(1.0 if r["gt"] in labels[:3] else 0.0)
        rank = next((k + 1 for k, lab in enumerate(labels) if lab == r["gt"]), None)
        gal_rr.append(1.0 / rank if rank else 0.0)

    # Contact sheet untuk pelabelan warna manual.
    cols, cell = 6, 180
    sheet_rows = math.ceil(len(crops_for_sheet) / cols)
    sheet = Image.new("RGB", (cols * cell, sheet_rows * (cell + 22)), "white")
    draw = ImageDraw.Draw(sheet)
    sheet_meta = []
    for idx, (rid, crop) in enumerate(crops_for_sheet):
        thumb = crop.copy()
        thumb.thumbnail((cell - 8, cell - 8))
        x = (idx % cols) * cell
        y = (idx // cols) * (cell + 22)
        sheet.paste(thumb, (x + 4, y + 4))
        draw.text((x + 4, y + cell + 2), rid, fill="black")
        sheet_meta.append({"id": rid, "index": idx})
    sheet_path = OUT / "color_contact_sheet.jpg"
    sheet.save(sheet_path, quality=90)
    (OUT / "color_contact_sheet.json").write_text(json.dumps(sheet_meta, indent=2), encoding="utf-8")

    result = {
        "model": {
            "yolo": os.getenv("AI_YOLO_MODEL", "yolov8n.pt"),
            "clip": os.getenv("AI_CLIP_MODEL", "openai/clip-vit-base-patch32"),
        },
        "dataset": {
            "source": DATA["source"],
            "images": len(rows),
            "classes": {c: len([r for r in rows if r["gt"] == c]) for c in classes},
            "criteria": DATA["criteria"],
        },
        "timing": {"loadSeconds": round(load_seconds, 1), "inferenceSeconds": round(elapsed, 1),
                   "msPerImage": round(1000 * elapsed / len(rows), 1)},
        "autofill": {
            "top1Crop": avg([1.0 if r["cropTop1Correct"] else 0.0 for r in rows]),
            "top3Crop": avg([1.0 if r["cropTop3Correct"] else 0.0 for r in rows]),
            "top1CropFamily": avg([1.0 if r["cropTop1FamilyCorrect"] else 0.0 for r in rows]),
            "top3CropFamily": avg([1.0 if r["cropTop3FamilyCorrect"] else 0.0 for r in rows]),
            "top1Full": avg([1.0 if r["fullTop1Correct"] else 0.0 for r in rows]),
            "top3Full": avg([1.0 if r["fullTop3Correct"] else 0.0 for r in rows]),
            "top1FullFamily": avg([1.0 if r["fullTop1FamilyCorrect"] else 0.0 for r in rows]),
            "macroPrecision": avg(precisions),
            "macroRecall": avg(recalls),
            "macroF1": avg(f1s),
            "meanConfidenceCorrect": avg(correct_confs),
            "meanConfidenceWrong": avg(wrong_confs),
            "confidenceAuc": auc(correct_confs, wrong_confs),
            "perClass": per_class,
        },
        "yolo": {
            "detectedRate": avg([1.0 if r["nDetections"] > 0 else 0.0 for r in rows]),
            "cropChangedRate": avg([1.0 if r["cropChanged"] else 0.0 for r in rows]),
            "meanIou": avg([r["iou"] for r in rows]),
            "medianIou": float(np.median([r["iou"] for r in rows])),
            "iou50": avg([1.0 if r["iou"] >= 0.5 else 0.0 for r in rows]),
            "iou75": avg([1.0 if r["iou"] >= 0.75 else 0.0 for r in rows]),
            "meanDetections": avg([r["nDetections"] for r in rows]),
        },
        "imageSimilarity": {
            "pairsPositive": len(pos), "pairsNegative": len(neg),
            "positiveMean": avg(pos), "negativeMean": avg(neg),
            "positiveStd": float(np.std(pos)), "negativeStd": float(np.std(neg)),
            "auc": auc(pos, neg),
            "bestThreshold": best_threshold(pair_scores, pair_labels),
            "equalErrorRate": equal_error_rate(pair_scores, pair_labels),
            "atThreshold05": {
                "tpr": avg([1.0 if s >= 0.5 else 0.0 for s in pos]),
                "fpr": avg([1.0 if s >= 0.5 else 0.0 for s in neg]),
            },
        },
        "retrieval": {
            "leaveOneOut": {
                "queries": len(ids), "top1": avg(loo_top1), "top3": avg(loo_top3), "mrr": avg(loo_rr),
            },
            "galleryOnePerClass": {
                "queries": len(gal_top1), "gallery": len(gal_ids),
                "top1": avg(gal_top1), "top3": avg(gal_top3), "mrr": avg(gal_rr),
            },
        },
        "colorPrediction": {
            "distribution": {c: sum(1 for r in rows if r["colorTop1"] == c) for c in color_names},
            "meanTop1Prob": avg([r["colorTop1Prob"] for r in rows]),
            "belowProductionThreshold014": avg([1.0 if r["colorTop1Prob"] < 0.14 else 0.0 for r in rows]),
        },
        "rows": rows,
    }
    (OUT / "visual_results.json").write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding="utf-8")
    printable = {k: result[k] for k in ("model", "dataset", "timing", "autofill", "yolo", "imageSimilarity", "retrieval", "colorPrediction")}
    printable["autofill"] = {k: v for k, v in printable["autofill"].items() if k != "perClass"}
    print(json.dumps(printable, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
