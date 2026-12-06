"""
Evaluasi retrieval semantik (embedding) untuk dataset teks TemuUNAIR.

Model yang diuji sama dengan produksi:
  sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2 (384 dimensi)

Jalankan:
  E:\\TemuUnair\\.venv-eval\\Scripts\\python.exe tools/ml_eval/eval_text_semantic.py
"""
from __future__ import annotations

import json
import math
import os
import time
from pathlib import Path

os.environ.setdefault("HF_HOME", str(Path(__file__).resolve().parents[2] / ".hf-cache"))
os.environ.setdefault("TOKENIZERS_PARALLELISM", "false")

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
DATA = json.loads((ROOT / "tools" / "ml_eval" / "data" / "text_eval.json").read_text(encoding="utf-8"))
OUT = ROOT / "tools" / "ml_eval" / "out"
OUT.mkdir(parents=True, exist_ok=True)
MODEL_ID = os.getenv("AI_TEXT_MODEL", "sentence-transformers/paraphrase-multilingual-MiniLM-L12-v2")


def searchable(doc: dict) -> str:
    return " ".join(
        str(doc.get(k) or "") for k in ("name", "description", "category", "color", "location")
    ).strip()


def metrics(order: list[str], relevant: list[str], k: int = 10) -> dict:
    rel = set(relevant)
    hit1 = 1.0 if order and order[0] in rel else 0.0
    hit3 = 1.0 if any(x in rel for x in order[:3]) else 0.0
    hit5 = 1.0 if any(x in rel for x in order[:5]) else 0.0
    rr = 0.0
    for i, doc_id in enumerate(order[:k]):
        if doc_id in rel:
            rr = 1.0 / (i + 1)
            break
    dcg = sum(1.0 / math.log2(i + 2) for i, doc_id in enumerate(order[:5]) if doc_id in rel)
    idcg = sum(1.0 / math.log2(i + 2) for i in range(min(len(relevant), 5)))
    return {"hit1": hit1, "hit3": hit3, "hit5": hit5, "rr": rr, "ndcg5": dcg / idcg if idcg else 0.0}


def avg(values: list[float]) -> float:
    return float(sum(values) / len(values)) if values else 0.0


def auc(pos: list[float], neg: list[float]) -> float:
    wins = 0.0
    for p in pos:
        for n in neg:
            wins += 1.0 if p > n else 0.5 if p == n else 0.0
    return wins / (len(pos) * len(neg)) if pos and neg else 0.0


def best_threshold(pairs: list[dict]) -> dict:
    scores = sorted({p["cosine"] for p in pairs})
    candidates = [scores[0] - 1e-6] + [(a + b) / 2 for a, b in zip(scores, scores[1:])] + [scores[-1] + 1e-6]
    best = None
    for t in candidates:
        tp = sum(1 for p in pairs if p["label"] == 1 and p["cosine"] >= t)
        fp = sum(1 for p in pairs if p["label"] == 0 and p["cosine"] >= t)
        fn = sum(1 for p in pairs if p["label"] == 1 and p["cosine"] < t)
        tn = sum(1 for p in pairs if p["label"] == 0 and p["cosine"] < t)
        acc = (tp + tn) / len(pairs)
        prec = tp / (tp + fp) if tp + fp else 0.0
        rec = tp / (tp + fn) if tp + fn else 0.0
        f1 = 2 * prec * rec / (prec + rec) if prec + rec else 0.0
        # EER: |FPR - FNR|
        fpr = fp / (fp + tn) if fp + tn else 0.0
        fnr = fn / (fn + tp) if fn + tp else 0.0
        row = {"threshold": round(t, 4), "accuracy": acc, "precision": prec, "recall": rec, "f1": f1,
               "fpr": fpr, "fnr": fnr, "eer_gap": abs(fpr - fnr)}
        if best is None or (acc, f1) > (best["accuracy"], best["f1"]):
            best = row
    eer = min(
        ((abs(r["fpr"] - r["fnr"]), (r["fpr"] + r["fnr"]) / 2) for r in
         ({"fpr": sum(1 for p in pairs if p["label"] == 0 and p["cosine"] >= t) /
                  max(1, sum(1 for p in pairs if p["label"] == 0)),
           "fnr": sum(1 for p in pairs if p["label"] == 1 and p["cosine"] < t) /
                  max(1, sum(1 for p in pairs if p["label"] == 1))}
          for t in candidates)),
        key=lambda x: x[0],
    )[1]
    best["eer"] = eer
    return best


def main() -> None:
    from sentence_transformers import SentenceTransformer

    docs = DATA["documents"]
    queries = DATA["queries"]
    pairs = DATA["pairs"]

    t0 = time.perf_counter()
    model = SentenceTransformer(MODEL_ID, device="cpu")
    load_seconds = time.perf_counter() - t0

    doc_texts = [f"{d['name']}. {d['description']}" for d in docs]
    doc_texts_full = [searchable(d) for d in docs]
    query_texts = [q["text"] for q in queries]

    t0 = time.perf_counter()
    doc_emb = model.encode(doc_texts, normalize_embeddings=True, convert_to_numpy=True)
    doc_emb_full = model.encode(doc_texts_full, normalize_embeddings=True, convert_to_numpy=True)
    q_emb = model.encode(query_texts, normalize_embeddings=True, convert_to_numpy=True)
    encode_seconds = time.perf_counter() - t0

    doc_ids = [d["id"] for d in docs]
    rows = []
    for i, q in enumerate(queries):
        sims = (doc_emb @ q_emb[i]).tolist()
        order = [doc_ids[j] for j in np.argsort(-np.array(sims))]
        sims_full = (doc_emb_full @ q_emb[i]).tolist()
        order_full = [doc_ids[j] for j in np.argsort(-np.array(sims_full))]
        rows.append({
            "id": q["id"], "query": q["text"], "relevant": q["relevant"],
            "order": order, "scores": [round(float(s), 4) for s in sims],
            "orderWithMetadata": order_full,
            "scoresWithMetadata": [round(float(s), 4) for s in sims_full],
            **metrics(order, q["relevant"]),
        })

    summary = {
        "hit1": avg([r["hit1"] for r in rows]),
        "hit3": avg([r["hit3"] for r in rows]),
        "hit5": avg([r["hit5"] for r in rows]),
        "mrr10": avg([r["rr"] for r in rows]),
        "ndcg5": avg([r["ndcg5"] for r in rows]),
    }
    summary_meta = {
        "hit1": avg([1.0 if r["orderWithMetadata"][0] in set(r["relevant"]) else 0.0 for r in rows]),
        "hit3": avg([1.0 if any(x in set(r["relevant"]) for x in r["orderWithMetadata"][:3]) else 0.0 for r in rows]),
        "mrr10": avg([next((1.0 / (i + 1) for i, x in enumerate(r["orderWithMetadata"][:10]) if x in set(r["relevant"])), 0.0) for r in rows]),
    }

    # Pasangan kalimat: cosine + ROC-AUC + threshold terbaik.
    left = model.encode([p["a"] for p in pairs], normalize_embeddings=True, convert_to_numpy=True)
    right = model.encode([p["b"] for p in pairs], normalize_embeddings=True, convert_to_numpy=True)
    pair_rows = []
    for i, p in enumerate(pairs):
        cos = float(np.dot(left[i], right[i]))
        pair_rows.append({**p, "cosine": round(cos, 4)})
    pos = [p["cosine"] for p in pair_rows if p["label"] == 1]
    neg = [p["cosine"] for p in pair_rows if p["label"] == 0]
    pair_summary = {
        "positives": len(pos), "negatives": len(neg),
        "positiveMean": avg(pos), "negativeMean": avg(neg),
        "positiveMin": min(pos), "negativeMax": max(neg),
        "positiveStd": float(np.std(pos)), "negativeStd": float(np.std(neg)),
        "auc": auc(pos, neg),
        "bestThreshold": best_threshold(pair_rows),
    }

    # Hybrid: skor TF-IDF produksi (dari lexical_results.json) + cosine MiniLM.
    lexical_path = OUT / "lexical_results.json"
    hybrid_summary = None
    hybrid_rows = []
    if lexical_path.exists():
        lex = json.loads(lexical_path.read_text(encoding="utf-8"))
        lex_by_query = {r["id"]: dict(zip(r["production"]["order"], r["production"]["scores"])) for r in lex["rows"]}
        hybrid_rows = []
        for i, q in enumerate(queries):
            lex_scores = lex_by_query.get(q["id"], {})
            sims = (doc_emb @ q_emb[i]).tolist()
            combined = []
            for j, d in enumerate(docs):
                l = float(lex_scores.get(d["id"], 0.0))
                s = float(sims[j])
                # Skor leksikal 0..1 dan cosine -1..1; cosine dinormalkan ke 0..1.
                combined.append((d["id"], 0.5 * l + 0.5 * max(0.0, s)))
            combined.sort(key=lambda x: -x[1])
            order = [x[0] for x in combined]
            hybrid_rows.append({
                "id": q["id"], "query": q["text"], "relevant": q["relevant"],
                "order": order, "scores": [round(float(x[1]), 4) for x in combined],
                **metrics(order, q["relevant"]),
            })
        hybrid_summary = {
            "hit1": avg([r["hit1"] for r in hybrid_rows]),
            "hit3": avg([r["hit3"] for r in hybrid_rows]),
            "hit5": avg([r["hit5"] for r in hybrid_rows]),
            "mrr10": avg([r["rr"] for r in hybrid_rows]),
            "ndcg5": avg([r["ndcg5"] for r in hybrid_rows]),
        }

    result = {
        "model": MODEL_ID,
        "documents": len(docs), "queries": len(queries), "pairs": len(pairs),
        "timing": {
            "loadSeconds": round(load_seconds, 2),
            "encodeSeconds": round(encode_seconds, 2),
            "sentencesPerSecond": round((len(doc_texts) + len(doc_texts_full) + len(query_texts) + 2 * len(pairs)) / encode_seconds, 2),
        },
        "summary": summary,
        "summaryWithMetadata": summary_meta,
        "pairSummary": pair_summary,
        "hybridSummary": hybrid_summary,
        "hybridRows": hybrid_rows if lexical_path.exists() else [],
        "rows": rows,
        "pairs": pair_rows,
    }
    (OUT / "semantic_results.json").write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding="utf-8")
    print(json.dumps({k: result[k] for k in ("model", "timing", "summary", "summaryWithMetadata", "pairSummary", "hybridSummary")}, indent=2))


if __name__ == "__main__":
    main()
