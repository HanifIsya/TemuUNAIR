"""Analisis lanjutan hasil evaluasi teks: per kelompok kueri, CI Wilson, dan daftar kesalahan."""
from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools" / "ml_eval" / "out"
lex = json.loads((OUT / "lexical_results.json").read_text(encoding="utf-8"))
sem = json.loads((OUT / "semantic_results.json").read_text(encoding="utf-8"))

lex_rows = {r["id"]: r for r in lex["rows"]}
sem_rows = {r["id"]: r for r in sem["rows"]}
hyb_rows = {r["id"]: r for r in sem.get("hybridRows", [])}

GROUPS = {
    "mudah (Q01-Q40)": lambda q: 1 <= int(q[1:]) <= 40,
    "parafrase (Q41-Q60)": lambda q: 41 <= int(q[1:]) <= 60,
    "salah ketik (Q61-Q64)": lambda q: 61 <= int(q[1:]) <= 64,
}


def wilson(k: int, n: int, z: float = 1.96) -> tuple[float, float]:
    if n == 0:
        return 0.0, 0.0
    p = k / n
    denom = 1 + z * z / n
    centre = (p + z * z / (2 * n)) / denom
    margin = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / denom
    return max(0.0, centre - margin), min(1.0, centre + margin)


def hit1(row):
    return 1 if row and row["order"] and row["order"][0] in row["relevant"] else 0


def hit3(row):
    return 1 if row and any(x in row["relevant"] for x in row["order"][:3]) else 0


def mrr(row, k=10):
    if not row:
        return 0.0
    for i, x in enumerate(row["order"][:k]):
        if x in row["relevant"]:
            return 1.0 / (i + 1)
    return 0.0


methods = {
    "Produksi (end-to-end)": {
        "rows": {q: {"order": r["productionEndToEnd"]["order"], "relevant": r["relevant"]} for q, r in lex_rows.items()},
    },
    "Produksi (ranking saja)": {
        "rows": {q: {"order": r["production"]["order"], "relevant": r["relevant"]} for q, r in lex_rows.items()},
    },
    "TF-IDF polos": {
        "rows": {q: {"order": r["baselinePlainTfidf"]["order"], "relevant": r["relevant"]} for q, r in lex_rows.items()},
    },
    "MiniLM (nama+deskripsi)": {
        "rows": {q: {"order": r["order"], "relevant": r["relevant"]} for q, r in sem_rows.items()},
    },
    "MiniLM (+kategori/warna/lokasi)": {
        "rows": {q: {"order": r["orderWithMetadata"], "relevant": r["relevant"]} for q, r in sem_rows.items()},
    },
    "Hibrida TF-IDF + MiniLM": {
        "rows": {q: {"order": r["order"], "relevant": r["relevant"]} for q, r in hyb_rows.items()},
    },
}

report = {"groups": {}, "methods": {}, "failures": {}, "candidateRecall": {}}
for gname, pred in GROUPS.items():
    qids = [q for q in lex_rows if pred(q)]
    report["groups"][gname] = {"n": len(qids), "queries": qids}
    report["methods"][gname] = {}
    for mname, m in methods.items():
        rows = [m["rows"].get(q) for q in qids]
        n = len(qids)
        h1 = sum(hit1(r) for r in rows)
        h3 = sum(hit3(r) for r in rows)
        report["methods"][gname][mname] = {
            "hit1": h1 / n, "hit3": h3 / n, "mrr": sum(mrr(r) for r in rows) / n,
            "hit1Ci": wilson(h1, n),
        }
    report["candidateRecall"][gname] = sum(1 for q in qids if lex_rows[q]["candidateRecall"]) / len(qids)

# Kegagalan produksi dan semantik pada kueri sulit.
for qid in [q for q in lex_rows if 41 <= int(q[1:]) <= 64]:
    lr = lex_rows[qid]
    sr = sem_rows[qid]
    hr = hyb_rows.get(qid)
    prod_row = {"order": lr["productionEndToEnd"]["order"], "relevant": lr["relevant"]}
    sem_row = {"order": sr["order"], "relevant": sr["relevant"]}
    hyb_row = {"order": hr["order"], "relevant": sr["relevant"]} if hr else None
    if hit1(prod_row) and hit1(sem_row) and hit1(hyb_row):
        continue
    report["failures"][qid] = {
        "query": lr["query"], "relevant": lr["relevant"],
        "production": {"order": lr["productionEndToEnd"]["order"][:3], "scores": lr["productionEndToEnd"]["scores"][:3],
                       "candidates": lr["productionEndToEnd"]["candidates"], "candidateRecall": lr["candidateRecall"]},
        "semantic": {"order": sr["order"][:3], "scores": sr["scores"][:3]},
        "hybrid": {"order": hr["order"][:3]} if hr else None,
    }

# Pasangan kalimat: FP/FN.
thr_lex = 0.35
thr_sem = sem["pairSummary"]["bestThreshold"]["threshold"]
report["pairs"] = {
    "lexicalThreshold": thr_lex,
    "semanticThreshold": thr_sem,
    "lexicalFalseNegatives": [p for p in lex["pairs"] if p["label"] == 1 and p["lexical"] < thr_lex],
    "lexicalFalsePositives": [p for p in lex["pairs"] if p["label"] == 0 and p["lexical"] >= thr_lex],
    "semanticFalseNegatives": [p for p in sem["pairs"] if p["label"] == 1 and p["cosine"] < thr_sem],
    "semanticFalsePositives": [p for p in sem["pairs"] if p["label"] == 0 and p["cosine"] >= thr_sem],
}

(OUT / "text_analysis.json").write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")

lines = ["| Metode | Kelompok | n | Hit@1 | 95% CI | Hit@3 | MRR@10 |", "|---|---|---:|---:|---|---:|---:|"]
for gname in GROUPS:
    for mname in methods:
        r = report["methods"][gname][mname]
        lines.append(f"| {mname} | {gname} | {report['groups'][gname]['n']} | {r['hit1']*100:.1f}% | "
                     f"{r['hit1Ci'][0]*100:.0f}-{r['hit1Ci'][1]*100:.0f}% | {r['hit3']*100:.1f}% | {r['mrr']:.3f} |")
lines.append("")
lines.append("**Recall kandidat rule-based (tahap ILIKE):** " + ", ".join(
    f"{g} {v*100:.1f}%" for g, v in report["candidateRecall"].items()) + ".")
(OUT / "text_tables.md").write_text("\n".join(lines), encoding="utf-8")
print(json.dumps({"methods": report["methods"], "candidateRecall": report["candidateRecall"]}, indent=2)[:6000])
print((OUT / "text_tables.md").read_text(encoding="utf-8"))
