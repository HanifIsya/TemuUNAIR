/**
 * Evaluasi kuantitatif metode pencarian teks produksi (rule-based expansion + TF-IDF).
 * Menjalankan fungsi rankSearch/lexicalSimilarity yang SAMA dengan backend, tanpa DB.
 *
 * Jalankan dari folder backend:
 *   npx tsx ../tools/ml_eval/rank_eval.ts
 */
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import path from "node:path";
import { rankSearch, searchableText, type SearchDoc } from "../../backend/src/lib/matching/search";
import { colorCodeFromText, expandTokens, lexicalSimilarity, normalizeText } from "../../backend/src/lib/matching/lexical";
import { COLORS } from "../../backend/src/lib/status";

interface Doc extends SearchDoc {
  id: string;
}
interface Query {
  id: string;
  text: string;
  relevant: string[];
}
interface Pair {
  id: string;
  a: string;
  b: string;
  label: 0 | 1;
}
interface Dataset {
  documents: Doc[];
  queries: Query[];
  pairs: Pair[];
}

const root = path.resolve(__dirname, "..", "..");
const data: Dataset = JSON.parse(readFileSync(path.join(__dirname, "data", "text_eval.json"), "utf8"));
const outDir = path.join(__dirname, "out");
mkdirSync(outDir, { recursive: true });

/** Baseline pembanding: TF-IDF tanpa kamus sinonim/frasa/stopword (token mentah). */
function plainTokens(text: string): string[] {
  return normalizeText(text).split(" ").filter((t) => t.length > 1);
}
function plainRank(queryText: string, docs: Doc[]) {
  const terms = [...new Set(plainTokens(queryText))];
  const docTokens = docs.map((d) => new Set(plainTokens(searchableText(d))));
  const df = new Map(terms.map((t) => [t, docTokens.reduce((n, s) => n + (s.has(t) ? 1 : 0), 0)]));
  const idf = (t: string) => Math.log(1 + docs.length / (1 + (df.get(t) ?? 0)));
  const total = terms.reduce((s, t) => s + idf(t), 0) || 1;
  return docs
    .map((item, i) => ({
      item,
      score: terms.reduce((s, t) => s + (docTokens[i]!.has(t) ? idf(t) : 0), 0) / total,
    }))
    .sort((a, b) => b.score - a.score);
}

function metrics(rankedIds: string[], relevant: string[], k = 10) {
  const rel = new Set(relevant);
  const hit1 = rankedIds[0] ? (rel.has(rankedIds[0]!) ? 1 : 0) : 0;
  const hit3 = rankedIds.slice(0, 3).some((id) => rel.has(id)) ? 1 : 0;
  const hit5 = rankedIds.slice(0, 5).some((id) => rel.has(id)) ? 1 : 0;
  let rr = 0;
  const first = rankedIds.findIndex((id) => rel.has(id));
  if (first >= 0 && first < k) rr = 1 / (first + 1);

  let dcg = 0;
  rankedIds.slice(0, 5).forEach((id, i) => {
    if (rel.has(id)) dcg += 1 / Math.log2(i + 2);
  });
  const ideal = Math.min(relevant.length, 5);
  let idcg = 0;
  for (let i = 0; i < ideal; i++) idcg += 1 / Math.log2(i + 2);
  const ndcg = idcg > 0 ? dcg / idcg : 0;
  return { hit1, hit3, hit5, rr, ndcg };
}

function avg(values: number[]): number {
  return values.length ? values.reduce((a, b) => a + b, 0) / values.length : 0;
}

const evalRows = data.queries.map((q) => {
  const prod = rankSearch(q.text, data.documents);
  const plain = plainRank(q.text, data.documents);
  const prodIds = prod.map((r) => r.item.id);
  const plainIds = plain.map((r) => r.item.id);

  // Mirror tahap kandidat SQL: dokumen harus mengandung salah satu permukaan
  // sinonim/frasa (ILIKE) ATAU kode warna yang disebut kueri.
  const variants = [...new Set(expandTokens(q.text).flatMap((g) => g.variants))].map((v) => v.toLowerCase());
  const colorCode = colorCodeFromText(q.text);
  const colors = new Set<string>();
  if (colorCode) colors.add(colorCode);
  const needle = q.text.toLowerCase();
  for (const [code, label] of Object.entries(COLORS)) {
    if (code !== "lainnya" && needle.includes(label.toLowerCase())) colors.add(code);
  }
  const passesCandidateFilter = (d: Doc) => {
    const hay = searchableText(d).toLowerCase();
    if (variants.some((v) => hay.includes(v))) return true;
    const code = colorCodeFromText(d.color ?? null);
    return code != null && colors.has(code);
  };
  const candidates = data.documents.filter(passesCandidateFilter);
  const e2e = rankSearch(q.text, candidates);
  const e2eIds = e2e.map((r) => r.item.id);
  const candidateHit = data.documents
    .filter((d) => q.relevant.includes(d.id))
    .some((d) => passesCandidateFilter(d));

  return {
    id: q.id,
    query: q.text,
    relevant: q.relevant,
    production: {
      order: prodIds,
      scores: prod.map((r) => r.score),
      ...metrics(prodIds, q.relevant),
    },
    productionEndToEnd: {
      candidates: candidates.length,
      order: e2eIds,
      scores: e2e.map((r) => r.score),
      ...metrics(e2eIds, q.relevant),
    },
    baselinePlainTfidf: {
      order: plainIds,
      scores: plain.map((r) => Math.round(r.score * 1000) / 1000),
      ...metrics(plainIds, q.relevant),
    },
    candidateRecall: candidateHit,
    top1: prodIds[0] ?? null,
    top1Score: prod[0]?.score ?? 0,
  };
});

const summary = {
  queries: evalRows.length,
  productionOracle: {
    hit1: avg(evalRows.map((r) => r.production.hit1)),
    hit3: avg(evalRows.map((r) => r.production.hit3)),
    hit5: avg(evalRows.map((r) => r.production.hit5)),
    mrr10: avg(evalRows.map((r) => r.production.rr)),
    ndcg5: avg(evalRows.map((r) => r.production.ndcg)),
    candidateRecall: avg(evalRows.map((r) => (r.candidateRecall ? 1 : 0))),
    zeroResult: evalRows.filter((r) => r.production.scores[0] === 0).length,
  },
  productionEndToEnd: {
    hit1: avg(evalRows.map((r) => r.productionEndToEnd.hit1)),
    hit3: avg(evalRows.map((r) => r.productionEndToEnd.hit3)),
    hit5: avg(evalRows.map((r) => r.productionEndToEnd.hit5)),
    mrr10: avg(evalRows.map((r) => r.productionEndToEnd.rr)),
    ndcg5: avg(evalRows.map((r) => r.productionEndToEnd.ndcg)),
    candidateRecall: avg(evalRows.map((r) => (r.candidateRecall ? 1 : 0))),
    zeroResult: evalRows.filter((r) => r.productionEndToEnd.order.length === 0).length,
  },
  baselinePlainTfidf: {
    hit1: avg(evalRows.map((r) => r.baselinePlainTfidf.hit1)),
    hit3: avg(evalRows.map((r) => r.baselinePlainTfidf.hit3)),
    hit5: avg(evalRows.map((r) => r.baselinePlainTfidf.hit5)),
    mrr10: avg(evalRows.map((r) => r.baselinePlainTfidf.rr)),
    ndcg5: avg(evalRows.map((r) => r.baselinePlainTfidf.ndcg)),
  },
};

const pairRows = data.pairs.map((p) => {
  const score = lexicalSimilarity({ name: p.a, description: "" }, { name: p.b, description: "" });
  return { ...p, lexical: score };
});
const pos = pairRows.filter((p) => p.label === 1).map((p) => p.lexical);
const neg = pairRows.filter((p) => p.label === 0).map((p) => p.lexical);
const pairSummary = {
  positives: pos.length,
  negatives: neg.length,
  positiveMean: avg(pos),
  negativeMean: avg(neg),
  positiveMin: Math.min(...pos),
  negativeMax: Math.max(...neg),
  threshold: 0.35,
  accuracyAt035: avg(pairRows.map((p) => ((p.lexical >= 0.35 ? 1 : 0) === p.label ? 1 : 0))),
};

const result = {
  generatedAt: new Date().toISOString(),
  method: "production rankSearch (expandTokens + TF-IDF) vs plain TF-IDF baseline",
  summary,
  pairSummary,
  rows: evalRows,
  pairs: pairRows,
};
writeFileSync(path.join(outDir, "lexical_results.json"), JSON.stringify(result, null, 2));
console.log(JSON.stringify({ summary, pairSummary, out: path.join(outDir, "lexical_results.json") }, null, 2));
