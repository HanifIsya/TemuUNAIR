"""
Analisis statistik tambahan untuk laporan evaluasi ML TemuUNAIR.

- Wilson 95% CI untuk proporsi (Hit@1/Hit@3).
- McNemar exact test untuk perbandingan metode berpasangan.
- EER (equal error rate) untuk kemiripan gambar.
- Akurasi warna dari label manual pada crop yang item-nya benar.

Output: tools/ml_eval/out/stats_summary.json
"""
from __future__ import annotations

import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools" / "ml_eval" / "out"

lex = json.loads((OUT / "lexical_results.json").read_text(encoding="utf-8"))
sem = json.loads((OUT / "semantic_results.json").read_text(encoding="utf-8"))
vis = json.loads((OUT / "visual_results.json").read_text(encoding="utf-8"))

lex_rows = {r["id"]: r for r in lex["rows"]}
sem_rows = {r["id"]: r for r in sem["rows"]}
hyb_rows = {r["id"]: r for r in sem.get("hybridRows", [])}


def wilson(k: int, n: int, z: float = 1.96) -> tuple[float, float]:
    if n == 0:
        return 0.0, 0.0
    p = k / n
    den = 1 + z * z / n
    c = (p + z * z / (2 * n)) / den
    m = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / den
    return max(0.0, c - m), min(1.0, c + m)


def binom_two_sided(k: int, n: int) -> float:
    """Exact two-sided binomial p-value, p=0.5 (McNemar exact)."""
    if n == 0:
        return 1.0
    def pmf(i: int) -> float:
        return math.comb(n, i) * (0.5 ** n)
    obs = pmf(k)
    return min(1.0, sum(pmf(i) for i in range(n + 1) if pmf(i) <= obs + 1e-12))


def mcnemar(a: dict[str, bool], b: dict[str, bool]) -> dict:
    ids = sorted(set(a) & set(b))
    a_only = sum(1 for i in ids if a[i] and not b[i])
    b_only = sum(1 for i in ids if b[i] and not a[i])
    p = binom_two_sided(min(a_only, b_only), a_only + b_only)
    return {
        "n": len(ids), "aOnly": a_only, "bOnly": b_only,
        "delta": (sum(b[i] for i in ids) - sum(a[i] for i in ids)) / len(ids),
        "pValue": round(p, 4),
    }


def hit1(row: dict) -> bool:
    return bool(row and row["order"] and row["order"][0] in row["relevant"])


def hit3(row: dict) -> bool:
    return bool(row and any(x in row["relevant"] for x in row["order"][:3]))


prod = {q: hit1({"order": r["productionEndToEnd"]["order"], "relevant": r["relevant"]}) for q, r in lex_rows.items()}
prod3 = {q: hit3({"order": r["productionEndToEnd"]["order"], "relevant": r["relevant"]}) for q, r in lex_rows.items()}
mini = {q: hit1(r) for q, r in sem_rows.items()}
mini3 = {q: hit3(r) for q, r in sem_rows.items()}
meta = {q: hit1({"order": r["orderWithMetadata"], "relevant": r["relevant"]}) for q, r in sem_rows.items()}
meta3 = {q: hit3({"order": r["orderWithMetadata"], "relevant": r["relevant"]}) for q, r in sem_rows.items()}
hyb = {q: hit1(r) for q, r in hyb_rows.items()}
hyb3 = {q: hit3(r) for q, r in hyb_rows.items()}
plain = {q: hit1({"order": r["baselinePlainTfidf"]["order"], "relevant": r["relevant"]}) for q, r in lex_rows.items()}
plain3 = {q: hit3({"order": r["baselinePlainTfidf"]["order"], "relevant": r["relevant"]}) for q, r in lex_rows.items()}

n = len(prod)
text_ci = {}
for name, d in [("production", prod), ("miniLM", mini), ("miniLM_meta", meta), ("hybrid", hyb), ("plain", plain)]:
    k = sum(d.values())
    text_ci[name] = {"k": k, "n": n, "acc": k / n, "ci": wilson(k, n)}
for name, d in [("production", prod3), ("miniLM", mini3), ("miniLM_meta", meta3), ("hybrid", hyb3), ("plain", plain3)]:
    k = sum(d.values())
    text_ci[name + "_hit3"] = {"k": k, "n": n, "acc": k / n, "ci": wilson(k, n)}

text_mcnemar = {
    "prod_vs_hybrid": mcnemar(prod, hyb),
    "prod_vs_miniLM": mcnemar(prod, mini),
    "prod_vs_miniLM_meta": mcnemar(prod, meta),
    "miniLM_vs_hybrid": mcnemar(mini, hyb),
    "prod_vs_plain": mcnemar(prod, plain),
}

rows = vis["rows"]
crop = {r["id"]: bool(r["cropTop1Correct"]) for r in rows}
full = {r["id"]: bool(r["fullTop1Correct"]) for r in rows}
crop3 = {r["id"]: bool(r["cropTop3Correct"]) for r in rows}
full3 = {r["id"]: bool(r["fullTop3Correct"]) for r in rows}
visual_ci = {
    "crop_top1": {"k": sum(crop.values()), "n": len(rows), "acc": sum(crop.values()) / len(rows),
                  "ci": wilson(sum(crop.values()), len(rows))},
    "crop_top3": {"k": sum(crop3.values()), "n": len(rows), "acc": sum(crop3.values()) / len(rows),
                  "ci": wilson(sum(crop3.values()), len(rows))},
    "full_top1": {"k": sum(full.values()), "n": len(rows), "acc": sum(full.values()) / len(rows),
                  "ci": wilson(sum(full.values()), len(rows))},
    "full_top3": {"k": sum(full3.values()), "n": len(rows), "acc": sum(full3.values()) / len(rows),
                  "ci": wilson(sum(full3.values()), len(rows))},
}
visual_mcnemar = {"crop_vs_full_top1": mcnemar(crop, full), "crop_vs_full_top3": mcnemar(crop3, full3)}

# EER sudah dihitung di eval_visual.py dari seluruh pasangan (positif/negatif).
image_eer = vis["imageSimilarity"].get("equalErrorRate")

# Label warna manual: hanya crop yang item-nya benar (13).
MANUAL_COLOR = {
    "351810": "abu-abu", "163117": "hitam", "1268": "cokelat", "11699": "hitam",
    "23023": "abu-abu", "34139": "cokelat", "84650": "hitam", "112626": "abu-abu",
    "114049": "merah", "115245": "hitam", "127660": "merah", "172617": "hijau",
    "233370": "hitam",
}
by_id = {r["id"]: r for r in rows}
color_rows = []
for rid, manual in MANUAL_COLOR.items():
    r = by_id[rid]
    color_rows.append({
        "id": rid, "item": r["gt"], "manualColor": manual,
        "predicted": r["colorTop1"], "prob": round(r["colorTop1Prob"], 4),
        "top3": r["colorTop3"],
        "top1Correct": r["colorTop1"] == manual,
        "top3Correct": manual in r["colorTop3"],
    })
ct1 = sum(1 for r in color_rows if r["top1Correct"])
ct3 = sum(1 for r in color_rows if r["top3Correct"])
color = {
    "labeled": len(color_rows),
    "top1": {"k": ct1, "n": len(color_rows), "acc": ct1 / len(color_rows), "ci": wilson(ct1, len(color_rows))},
    "top3": {"k": ct3, "n": len(color_rows), "acc": ct3 / len(color_rows), "ci": wilson(ct3, len(color_rows))},
    "rows": color_rows,
}

summary = {
    "text": {"n": n, "ci": text_ci, "mcnemar": text_mcnemar},
    "visual": {"n": len(rows), "ci": visual_ci, "mcnemar": visual_mcnemar,
               "imageSimilarityEer": image_eer},
    "color": color,
}
(OUT / "stats_summary.json").write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")
print(json.dumps(summary, indent=2, ensure_ascii=False))
