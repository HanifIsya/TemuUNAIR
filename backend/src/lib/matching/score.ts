/**
 * scoreMatch — fungsi murni penilaian kecocokan laporan hilang ↔ temuan (README §7, backend-design §4.6).
 * Hasil hanya REKOMENDASI, bukan bukti kepemilikan.
 *
 * Komponen (0–1, atau null bila tidak tersedia):
 *  - semantic : embedding teks dari layanan AI bila ada; selain itu kemiripan leksikal nama + deskripsi
 *  - attribute: kategori (0,6) + warna (0,4); kondisi diabaikan
 *  - visual   : cosine embedding gambar dari layanan AI; null bila belum ada
 *  - location : kedekatan pada hierarki lokasi
 *  - time     : temuan tidak jauh sebelum kehilangan; turun linear sampai dateWindowDays
 * Komponen null tidak dihitung; bobot sisanya dinormalisasi ulang.
 *
 * ciri_khusus & nomor_seri TIDAK PERNAH menjadi input (tipe MatchInput sengaja tidak memuatnya).
 */
import { colorCodeFromText, lexicalSimilarity, round3, tokenize, diceCoefficient } from "./lexical";

export type ComponentKey = "semantic" | "attribute" | "visual" | "location" | "time";

export interface MatchConfig {
  minScore: number;
  highScore: number;
  weights: Record<ComponentKey, number>;
  dateWindowDays: number;
}

export const DEFAULT_MATCH_CONFIG: MatchConfig = {
  minScore: 75,
  highScore: 85,
  weights: { semantic: 0.3, attribute: 0.25, visual: 0.2, location: 0.15, time: 0.1 },
  dateWindowDays: 60,
};

export interface MatchInput {
  name: string;
  description: string;
  categoryId: string | number;
  colorCode: string;
  colorOther: string | null;
  locationId: string | number;
  occurredDate: string; // YYYY-MM-DD
  occurredTime: string | null; // HH:MM[:SS]
  textEmbedding?: number[] | null;
  imageEmbedding?: number[] | null;
  embeddingModel?: string | null;
}

export interface LocationNode {
  parentId: string | null;
  kind: "kampus" | "gedung" | "titik";
}
export type LocationTree = Map<string, LocationNode>;

export type Band = "tinggi" | "tinjau" | "rendah";

export interface MatchResult {
  score: number;
  band: Band;
  components: Record<ComponentKey, number | null> & { semanticMethod: "lexical" | "embedding" };
  matchedAttributes: string[];
  differentAttributes: string[];
}

/** Kemiripan warna 0–1. Warna serumpun (navy~biru, silver~abu-abu, …) = 0,5. */
const COLOR_FAMILY: Record<string, string> = {
  biru: "biru",
  navy: "biru",
  silver: "abu",
  abu_abu: "abu",
  merah: "merah",
  pink: "merah",
  kuning: "kuning",
  oranye: "kuning",
};

function resolveColor(code: string, other: string | null): string | null {
  if (code !== "lainnya") return code;
  return colorCodeFromText(other); // "Hitam pekat" → hitam
}

export function colorSimilarity(
  a: { colorCode: string; colorOther: string | null },
  b: { colorCode: string; colorOther: string | null },
): number {
  const ca = resolveColor(a.colorCode, a.colorOther);
  const cb = resolveColor(b.colorCode, b.colorOther);
  if (ca && cb) {
    if (ca === cb) return 1;
    if (COLOR_FAMILY[ca] && COLOR_FAMILY[ca] === COLOR_FAMILY[cb]) return 0.5;
    return 0;
  }
  // Keduanya "lainnya" tanpa warna dikenal → bandingkan teks bebasnya.
  if (a.colorCode === "lainnya" && b.colorCode === "lainnya" && a.colorOther && b.colorOther) {
    const sim = diceCoefficient(tokenize(a.colorOther), tokenize(b.colorOther));
    return sim >= 0.5 ? 1 : sim > 0 ? 0.5 : 0;
  }
  return 0;
}

export function attributeSimilarity(a: MatchInput, b: MatchInput): { score: number; category: boolean; color: number } {
  const category = String(a.categoryId) === String(b.categoryId);
  const color = colorSimilarity(a, b);
  return { score: round3(0.6 * (category ? 1 : 0) + 0.4 * color), category, color };
}

function ancestors(id: string, tree: LocationTree): string[] {
  const chain: string[] = [];
  let cur: string | null = id;
  let guard = 0;
  while (cur && guard++ < 20) {
    chain.push(cur);
    cur = tree.get(cur)?.parentId ?? null;
  }
  return chain;
}

/**
 * Kedekatan lokasi:
 *  1    lokasi sama
 *  0,75 satu berada di dalam yang lain, atau bersaudara di bawah gedung yang sama
 *  0,4  berbeda gedung tetapi kampus sama
 *  0    beda kampus / tidak berhubungan
 */
export function locationSimilarity(a: string | number, b: string | number, tree: LocationTree): number {
  const ia = String(a);
  const ib = String(b);
  if (ia === ib) return 1;
  const ca = ancestors(ia, tree);
  const cb = ancestors(ib, tree);
  if (ca.includes(ib) || cb.includes(ia)) {
    // Kampus vs titik di dalamnya terlalu luas untuk dianggap dekat.
    const outer = ca.includes(ib) ? ib : ia;
    return tree.get(outer)?.kind === "kampus" ? 0.4 : 0.75;
  }
  const common = ca.find((x) => cb.includes(x));
  if (!common) return 0;
  const kind = tree.get(common)?.kind;
  if (kind === "gedung") return 0.75;
  if (kind === "kampus") return 0.4;
  return 0;
}

function toEpochHours(date: string, time: string | null): number {
  const [y, m, d] = date.split("-").map(Number) as [number, number, number];
  const [hh, mm] = (time ?? "12:00").split(":").map(Number) as [number, number];
  return Date.UTC(y, m - 1, d, hh, mm) / 3_600_000;
}

/**
 * Kompatibilitas waktu (lost = waktu hilang, found = waktu ditemukan):
 *  - temuan lebih dari 24 jam SEBELUM kehilangan → 0 (tidak masuk akal)
 *  - temuan ≤ 24 jam sebelum s.d. tepat setelah kehilangan → 1 (toleransi perkiraan waktu)
 *  - setelahnya turun linear sampai 0 pada dateWindowDays
 */
export function timeSimilarity(
  lost: { occurredDate: string; occurredTime: string | null },
  found: { occurredDate: string; occurredTime: string | null },
  dateWindowDays: number,
): number {
  const bothTimed = lost.occurredTime != null && found.occurredTime != null;
  const lostH = toEpochHours(lost.occurredDate, bothTimed ? lost.occurredTime : null);
  const foundH = toEpochHours(found.occurredDate, bothTimed ? found.occurredTime : null);
  const deltaH = foundH - lostH;
  if (deltaH < -24) return 0;
  if (deltaH <= 0) return 1;
  const windowH = dateWindowDays * 24;
  if (deltaH >= windowH) return 0;
  return round3(1 - deltaH / windowH);
}

export function cosineSimilarity(a: number[] | null | undefined, b: number[] | null | undefined): number | null {
  if (!a || !b || a.length === 0 || a.length !== b.length) return null;
  let dot = 0;
  let na = 0;
  let nb = 0;
  for (let i = 0; i < a.length; i++) {
    if (!Number.isFinite(a[i]) || !Number.isFinite(b[i])) return null;
    dot += a[i]! * b[i]!;
    na += a[i]! * a[i]!;
    nb += b[i]! * b[i]!;
  }
  if (na === 0 || nb === 0) return null;
  const cosine = dot / Math.sqrt(na * nb);
  return Number.isFinite(cosine) ? round3(Math.min(1, Math.max(0, cosine))) : null;
}

export function bandOf(score: number, config: Pick<MatchConfig, "minScore" | "highScore">): Band {
  if (score >= config.highScore) return "tinggi";
  if (score >= config.minScore) return "tinjau";
  return "rendah";
}

/** Gabungkan komponen dengan bobot; komponen null dilewati dan bobot sisanya dinormalisasi. */
export function combine(components: Record<ComponentKey, number | null>, weights: Record<ComponentKey, number>): number {
  let sumW = 0;
  let acc = 0;
  for (const key of Object.keys(weights) as ComponentKey[]) {
    const value = components[key];
    const w = weights[key];
    if (value == null || w <= 0) continue;
    sumW += w;
    acc += w * value;
  }
  if (sumW === 0) return 0;
  return Math.round((100 * acc) / sumW);
}

export function scoreMatch(lost: MatchInput, found: MatchInput, config: MatchConfig, tree: LocationTree): MatchResult {
  const compatibleModels = !!lost.embeddingModel && lost.embeddingModel === found.embeddingModel;
  const embeddingSemantic = compatibleModels ? cosineSimilarity(lost.textEmbedding, found.textEmbedding) : null;
  const semantic = embeddingSemantic ?? lexicalSimilarity(lost, found);
  const attr = attributeSimilarity(lost, found);
  // Visual bukan bukti mandiri: kategori dan deskripsi harus mendukung lebih dulu.
  const visual = compatibleModels && attr.category && semantic >= 0.5
    ? cosineSimilarity(lost.imageEmbedding, found.imageEmbedding)
    : null;
  const location = locationSimilarity(lost.locationId, found.locationId, tree);
  const time = timeSimilarity(lost, found, config.dateWindowDays);

  const components = { semantic, attribute: attr.score, visual, location, time };
  const score = combine(components, config.weights);

  const matched: string[] = [];
  const different: string[] = [];
  (semantic >= 0.5 ? matched : different).push("deskripsi");
  (attr.category ? matched : different).push("kategori");
  (attr.color >= 0.5 ? matched : different).push("warna");
  (location >= 0.75 ? matched : different).push("lokasi");
  (time >= 0.5 ? matched : different).push("waktu");
  if (visual != null) (visual >= 0.5 ? matched : different).push("foto");

  return {
    score,
    band: bandOf(score, config),
    components: { ...components, semanticMethod: embeddingSemantic != null ? "embedding" : "lexical" },
    matchedAttributes: matched,
    differentAttributes: different,
  };
}
