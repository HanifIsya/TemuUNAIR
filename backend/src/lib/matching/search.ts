/**
 * Pencocokan pencarian barang berdasarkan deskripsi bebas (metode ML #1).
 *
 * Kueri bebas ("dompet kulit cokelat ada kartu atm") dipecah menjadi token kanonik
 * (sinonim ID↔EN + frasa), lalu tiap laporan publik dinilai dengan TF-IDF:
 * token yang jarang muncul di korpus berbobot lebih besar. Skor 0–1, hasil diurutkan
 * menurut skor (relevansi) lalu yang terbaru.
 *
 * Aturan:
 *  - hanya status publik; `ciri_khusus` / `nomor_seri` TIDAK PERNAH menjadi input;
 *  - deterministik & offline — tanpa layanan AI (embedding AI dipakai untuk pencocokan
 *    laporan hilang ↔ temuan di `matching/score.ts`, bukan untuk peringkat pencarian).
 *
 * Dua tahap agar paginasi konsisten dan memori kecil:
 *  1. ambil kolom ringan seluruh laporan yang cocok (tanpa embedding);
 *  2. ranking TF-IDF di memori, potong halaman, lalu ambil baris lengkap hanya untuk
 *     halaman itu (embedding & data join berat tidak ikut diranking).
 */
import { query } from "../db";
import { escapeLike } from "../format";
import { locationSubtreeSql } from "../locations";
import { REPORT_SELECT, toReportDto, type ReportRow } from "../reports";
import { COLORS, PUBLIC_REPORT_STATUSES, type ColorCode } from "../status";
import type { UserRow } from "../users";
import { colorCodeFromText, expandSearchTokens, normalizeText, round3, tokenize } from "./lexical";

export type SearchSort = "relevance" | "recent";

export interface SearchOptions {
  q: string;
  type?: "lost" | "found";
  categoryId?: number;
  colorCode?: ColorCode;
  locationId?: number;
  dateFrom?: string;
  dateTo?: string;
  status?: string;
  /** `relevance` (default) = TF-IDF menurun; `recent` = laporan terbaru dulu. */
  sort?: SearchSort;
  page: number;
  limit: number;
}

export interface SearchDoc {
  kode?: string;
  name: string;
  description: string;
  category?: string | null;
  color?: string | null;
  location?: string | null;
}

export interface Ranked<T> {
  item: T;
  /** Relevansi 0–1. */
  score: number;
}

/** Teks yang boleh dicocokkan (tidak pernah ciri khusus / nomor seri). */
export function searchableText(d: SearchDoc): string {
  return `${d.name} ${d.description} ${d.category ?? ""} ${d.color ?? ""} ${d.location ?? ""} ${d.kode ?? ""}`;
}

/**
 * Peringkat TF-IDF atas token kanonik. Token yang hanya muncul di sedikit kandidat
 * (mis. kode unik, merek) berbobot lebih besar; frasa utuh menambah bonus kecil.
 */
export function rankSearch<T extends SearchDoc>(queryText: string, docs: T[]): Ranked<T>[] {
  const terms = tokenize(queryText);
  if (terms.length === 0 || docs.length === 0) return [];

  const docTokens = docs.map((d) => new Set(tokenize(searchableText(d))));
  const nameTokens = docs.map((d) => new Set(tokenize(d.name)));
  const phrase = normalizeText(queryText);

  const rank = (queryTerms: string[]): Ranked<T>[] => {
    const contentTerms = queryTerms.filter((t) => colorCodeFromText(t) === null);
    const df = new Map(queryTerms.map((t) => [t, docTokens.reduce((n, s) => n + Number(s.has(t)), 0)]));
    const idf = (t: string) => Math.log(1 + docs.length / (1 + (df.get(t) ?? 0)));
    const totalWeight = queryTerms.reduce((sum, t) => sum + idf(t), 0) || 1;
    return docs
      .map((item, i) => {
        // Jika kueri menyebut barang/deskripsi, warna saja tidak membuktikan relevansi.
        if (contentTerms.length && !contentTerms.some((t) => docTokens[i]!.has(t))) return { item, score: 0 };
        const hit = queryTerms.reduce((sum, t) => sum + (docTokens[i]!.has(t) ? idf(t) : 0), 0);
        const nameHit = queryTerms.reduce((sum, t) => sum + (nameTokens[i]!.has(t) ? idf(t) : 0), 0);
        let score = 0.7 * (hit / totalWeight) + 0.3 * (nameHit / totalWeight);
        // Bonus frasa utuh: hanya di nama+deskripsi (bukan hasil sambung kategori+warna).
        if (phrase.length > 3 && normalizeText(`${item.name} ${item.description}`).includes(phrase)) {
          score = Math.min(1, score + 0.15);
        }
        return { item, score: round3(score) };
      })
      .filter((r) => Math.round(r.score * 100) > 0)
      .sort((a, b) => b.score - a.score);
  };
  const exact = rank(terms);
  // Pertahankan hasil exact/brand; koreksi typo hanya jika tidak ada hasil relevan.
  return exact.length ? exact : rank(expandSearchTokens(queryText).map((g) => g.canonical));
}

/** Kode warna yang disebut kueri (label Indonesia/Inggris + sinonim warna). */
function colorsInQuery(q: string): string[] {
  const out = new Set<string>();
  const byText = colorCodeFromText(q);
  if (byText) out.add(byText);
  const needle = q.toLowerCase();
  for (const [code, label] of Object.entries(COLORS)) {
    const l = label.toLowerCase();
    if (code !== "lainnya" && needle.includes(l)) out.add(code);
  }
  return [...out];
}

function colorText(r: { color_code: ColorCode; color_other: string | null }): string {
  return r.color_code === "lainnya" ? (r.color_other ?? "") : COLORS[r.color_code];
}

/** Baris ringan untuk ranking — sengaja tanpa `r.*` (embedding tidak perlu diambil). */
interface CandidateRow {
  id: string;
  kode: string;
  name: string;
  description: string;
  color_code: ColorCode;
  color_other: string | null;
  location_text: string | null;
  created_at: Date;
  category_name: string;
  location_name: string;
}

interface CandidateDoc extends SearchDoc {
  id: string;
  createdAt: Date;
}

/** Terbaru dulu; id dipakai sebagai tie-breaker agar deterministik. */
function byNewest(a: CandidateDoc, b: CandidateDoc): number {
  return b.createdAt.getTime() - a.createdAt.getTime() || Number(b.id) - Number(a.id);
}

export interface SearchResult {
  items: ReturnType<typeof toReportDto>[];
  page: number;
  limit: number;
  total: number;
  /** Metode peringkat: leksikal (TF-IDF), bukan embedding. */
  method: "lexical";
}

/**
 * Cari laporan publik yang cocok dengan deskripsi bebas.
 * Kandidat diambil dengan pola ILIKE atas permukaan token (sinonim/frasa), lalu
 * diranking TF-IDF di memori. Hasil nol/warna-saja dibuang sebelum menghitung
 * `total` dan mengambil halaman.
 */
export async function searchReports(viewer: UserRow, opts: SearchOptions): Promise<SearchResult> {
  const startedAt = Date.now();
  const record = (total: number) => console.info(JSON.stringify({
    event: "report_search", method: "lexical", total, zeroResult: total === 0,
    queryLength: opts.q.length, durationMs: Date.now() - startedAt,
  }));
  // Tahap 1 tidak memakai id penonton; parameter mulai dari $1 agar tidak ada parameter menganggur.
  const params: unknown[] = [];
  const p = (v: unknown) => {
    params.push(v);
    return `$${params.length}`;
  };
  const where: string[] = [`r.status = ANY(${p(PUBLIC_REPORT_STATUSES)})`];
  if (opts.type) where.push(`r.type = ${p(opts.type)}`);
  if (opts.categoryId) where.push(`r.category_id = ${p(opts.categoryId)}`);
  if (opts.colorCode) where.push(`r.color_code = ${p(opts.colorCode)}`);
  if (opts.locationId) {
    params.push(opts.locationId);
    where.push(`r.location_id IN ${locationSubtreeSql(params.length)}`);
  }
  if (opts.dateFrom) where.push(`r.occurred_date >= ${p(opts.dateFrom)}`);
  if (opts.dateTo) where.push(`r.occurred_date <= ${p(opts.dateTo)}`);
  if (opts.status) where.push(`r.status = ${p(opts.status)}`);

  const patterns = [...new Set(expandSearchTokens(opts.q).flatMap((g) => g.variants))].map((v) => `%${escapeLike(v)}%`);
  const colors = colorsInQuery(opts.q);
  if (patterns.length === 0 && colors.length === 0) {
    // Kueri tanpa kata bermakna (mis. hanya stopword) → tidak ada yang bisa dicocokkan.
    record(0);
    return { items: [], page: opts.page, limit: opts.limit, total: 0, method: "lexical" };
  }

  const clauses: string[] = [];
  if (patterns.length) {
    const pat = p(patterns);
    clauses.push(
      `(r.name ILIKE ANY(${pat}::text[]) OR r.description ILIKE ANY(${pat}::text[]) OR r.location_text ILIKE ANY(${pat}::text[])
        OR c.name ILIKE ANY(${pat}::text[]) OR l.name ILIKE ANY(${pat}::text[]) OR r.color_other ILIKE ANY(${pat}::text[])
        OR r.kode ILIKE ANY(${pat}::text[]))`,
    );
  }
  if (colors.length) clauses.push(`r.color_code = ANY(${p(colors)}::text[])`);
  where.push(`(${clauses.join(" OR ")})`);

  const rows = await query<CandidateRow>(
    `SELECT r.id, r.kode, r.name, r.description, r.color_code, r.color_other, r.location_text, r.created_at,
             c.name AS category_name, l.name AS location_name
       FROM reports r
       JOIN categories c ON c.id = r.category_id
       JOIN locations  l ON l.id = r.location_id
      WHERE ${where.join(" AND ")}
      ORDER BY r.created_at DESC, r.id DESC`,
    params,
  );

  const docs: CandidateDoc[] = rows.map((row) => ({
    id: row.id,
    kode: row.kode,
    createdAt: row.created_at,
    name: row.name,
    description: row.description,
    category: row.category_name,
    color: colorText(row),
    // Detail lokasi ikut dinilai (mis. "meja area baca lantai 2").
    location: [row.location_name, row.location_text].filter(Boolean).join(" "),
  }));
  const ranked = rankSearch(opts.q, docs);
  const total = ranked.length;
  if (opts.sort === "recent") ranked.sort((a, b) => byNewest(a.item, b.item));

  const offset = (opts.page - 1) * opts.limit;
  const pageRanked = ranked.slice(offset, offset + opts.limit);
  const pageIds = pageRanked.map((r) => r.item.id);
  const pageRows =
    pageIds.length === 0
      ? []
      : await query<ReportRow>(`${REPORT_SELECT} WHERE r.id = ANY($2::bigint[]) AND r.status = ANY($3::text[])`, [viewer.id, pageIds, PUBLIC_REPORT_STATUSES]);
  const byId = new Map(pageRows.map((row) => [row.id, row]));
  const items = pageRanked.flatMap((r) => {
    const row = byId.get(r.item.id);
    return row ? [toReportDto(row, viewer, Math.round(r.score * 100))] : [];
  });
  record(total);
  return { items, page: opts.page, limit: opts.limit, total, method: "lexical" };
}
