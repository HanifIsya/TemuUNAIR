/** Post-fix regression on the original development suite; preserves all baseline artifacts. */
import assert from "node:assert/strict";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import path from "node:path";
import { expandSearchTokens, colorCodeFromText } from "../../backend/src/lib/matching/lexical";
import { rankSearch, searchableText, type SearchDoc } from "../../backend/src/lib/matching/search";
import { COLORS } from "../../backend/src/lib/status";

type Doc = SearchDoc & { id: string };
const data = JSON.parse(readFileSync(path.join(__dirname, "data/text_eval.json"), "utf8")) as {
  documents: Doc[]; queries: { id: string; text: string; relevant: string[] }[];
};
const rows = data.queries.map((q) => {
  const variants = expandSearchTokens(q.text).flatMap((g) => g.variants);
  const colors = new Set([colorCodeFromText(q.text)]);
  for (const [code, label] of Object.entries(COLORS)) {
    if (code !== "lainnya" && q.text.toLowerCase().includes(label.toLowerCase())) colors.add(code);
  }
  const candidates = data.documents.filter((d) => variants.some((v) => searchableText(d).toLowerCase().includes(v)) || colors.has(colorCodeFromText(d.color)) && colorCodeFromText(d.color) !== null);
  const ranked = rankSearch(q.text, candidates);
  assert(ranked.every((r) => Math.round(r.score * 100) > 0), `zero score: ${q.id}`);
  const first = ranked.findIndex((r) => q.relevant.includes(r.item.id));
  return {
    id: q.id, query: q.text, group: Number(q.id.slice(1)) <= 40 ? "easy" : Number(q.id.slice(1)) <= 60 ? "paraphrase" : "typo",
    candidateRecall: candidates.some((d) => q.relevant.includes(d.id)),
    hit1: first === 0, hit3: first >= 0 && first < 3, rr: first >= 0 && first < 10 ? 1 / (first + 1) : 0,
    results: ranked.map((r) => ({ id: r.item.id, searchScore: Math.round(r.score * 100) })),
  };
});
function summarize(subset: typeof rows) {
  const n = subset.length;
  return {
    queries: n, hit1: subset.filter((r) => r.hit1).length / n, hit3: subset.filter((r) => r.hit3).length / n,
    mrr10: subset.reduce((sum, r) => sum + r.rr, 0) / n,
    candidateRecall: subset.filter((r) => r.candidateRecall).length / n,
    zeroResult: subset.filter((r) => !r.results.length).length,
  };
}
const summary = Object.fromEntries(["all", "easy", "paraphrase", "typo"].map((group) => [group, summarize(rows.filter((r) => group === "all" || r.group === group))]));
assert(summary.easy!.hit1 === 1, "Easy-query regression");
const output = {
  generatedAt: new Date().toISOString(),
  caveat: "Development/regression suite, not held-out accuracy. Candidate stage is an ILIKE mirror; real PostgreSQL is tested separately by test:api.",
  summary, rows,
};
const out = path.join(__dirname, "out/production_text_results.json");
mkdirSync(path.dirname(out), { recursive: true });
writeFileSync(out, JSON.stringify(output, null, 2));
console.log(JSON.stringify({ summary, out }, null, 2));
