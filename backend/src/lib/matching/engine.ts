/**
 * Mesin matching berbasis DB. Semua fungsi menerima `client` (bisa Pool, PoolClient, atau Client
 * milik skrip seed) dan TIDAK membuka transaksi sendiri — pemanggil yang mengatur transaksi & lock.
 *
 * Aturan (backend-design §5.1):
 *  - matching dihitung untuk semua laporan yang belum final, termasuk menunggu_verifikasi;
 *  - match dengan laporan final (selesai/ditolak/dibatalkan) ditandai `diabaikan`;
 *  - notifikasi `match` dikirim SEKALI per pasangan (matches.notified), hanya bila KEDUA laporan
 *    sudah terverifikasi (status publik & belum final) dan skor ≥ minScore;
 *  - status turunan aktif/menunggu_klaim/tersimpan_lnf ⇄ potensi_cocok ⇄ proses_verifikasi.
 */
import type { Queryable } from "../db";
import { notify } from "../notifications";
import { changeReportStatus } from "../reports";
import type { ReportStatus } from "../status";
import { scoreMatch, type LocationTree, type MatchConfig, type MatchInput } from "./score";

export const ALGORITHM_VERSION = "rule-v2";
/** Pasangan di bawah skor ini tidak disimpan (mengurangi derau di monitoring admin). */
export const STORE_MIN_SCORE = 40;

export const FINAL_STATUSES: ReportStatus[] = ["selesai", "ditolak", "dibatalkan"];
/** Status turunan yang boleh diubah otomatis oleh matching/klaim. */
export const DERIVABLE_STATUSES: ReportStatus[] = [
  "aktif",
  "menunggu_klaim",
  "tersimpan_lnf",
  "potensi_cocok",
  "proses_verifikasi",
  "menunggu_pertemuan",
  "terjadwal",
];
/** "Terverifikasi dan masih berjalan": publik dan belum final. */
export const VERIFIED_ACTIVE_STATUSES: ReportStatus[] = [
  "aktif",
  "menunggu_klaim",
  "tersimpan_lnf",
  "potensi_cocok",
  "proses_verifikasi",
  "menunggu_pertemuan",
  "terjadwal",
];

const AUTO_REASON = "Pembaruan otomatis dari hasil matching.";
const CLAIM_REASON = "Pembaruan otomatis dari proses klaim & serah terima.";

/** Urutkan id laporan menaik — semua transaksi mengunci baris laporan dalam urutan ini (cegah deadlock). */
export function sortIds(ids: Iterable<string>): string[] {
  return [...new Set(ids)].sort((a, b) => Number(a) - Number(b));
}

export interface StoredMatchConfig extends MatchConfig {
  updatedById: string | null;
  updatedByName: string | null;
  updatedAt: Date;
}

export async function loadMatchConfig(client: Queryable): Promise<StoredMatchConfig> {
  const { rows } = await client.query<{
    min_score: number;
    high_score: number;
    w_semantic: string;
    w_attribute: string;
    w_visual: string;
    w_location: string;
    w_time: string;
    date_window_days: number;
    updated_by_id: string | null;
    updated_by_name: string | null;
    updated_at: Date;
  }>(
    `SELECT mc.*, u.name AS updated_by_name FROM match_config mc
       LEFT JOIN users u ON u.id = mc.updated_by_id WHERE mc.id = 1`,
  );
  const r = rows[0];
  if (!r) throw new Error("match_config belum diisi (jalankan db:seed).");
  return {
    minScore: r.min_score,
    highScore: r.high_score,
    weights: {
      semantic: Number(r.w_semantic),
      attribute: Number(r.w_attribute),
      visual: Number(r.w_visual),
      location: Number(r.w_location),
      time: Number(r.w_time),
    },
    dateWindowDays: r.date_window_days,
    updatedById: r.updated_by_id,
    updatedByName: r.updated_by_name,
    updatedAt: r.updated_at,
  };
}

export async function loadLocationTree(client: Queryable): Promise<LocationTree> {
  const { rows } = await client.query<{ id: string; parent_id: string | null; kind: "kampus" | "gedung" | "titik" }>(
    "SELECT id, parent_id, kind FROM locations",
  );
  return new Map(rows.map((r) => [r.id, { parentId: r.parent_id, kind: r.kind }]));
}

interface MatchableRow {
  id: string;
  kode: string;
  type: "lost" | "found";
  status: ReportStatus;
  reporter_id: string;
  name: string;
  description: string;
  category_id: string;
  color_code: string;
  color_other: string | null;
  location_id: string;
  occurred_date: string;
  occurred_time: string | null;
  text_embedding: number[] | null;
  image_embedding: number[] | null;
  embedding_model: string | null;
}

// Kolom eksplisit: ciri_khusus / nomor_seri sengaja TIDAK diambil. Tanggal sebagai teks (bebas zona waktu).
const MATCHABLE_COLUMNS = `id, kode, type, status, reporter_id, name, description, category_id, color_code, color_other,
  location_id, occurred_date::text AS occurred_date, occurred_time::text AS occurred_time, text_embedding, image_embedding, embedding_model`;

function toInput(r: MatchableRow): MatchInput {
  return {
    name: r.name,
    description: r.description,
    categoryId: r.category_id,
    colorCode: r.color_code,
    colorOther: r.color_other,
    locationId: r.location_id,
    occurredDate: r.occurred_date,
    occurredTime: r.occurred_time,
    textEmbedding: r.text_embedding,
    imageEmbedding: r.image_embedding,
    embeddingModel: r.embedding_model,
  };
}

/** Tandai `diabaikan` semua match laporan final. Mengembalikan id laporan lawan yang terdampak. */
async function retireMatchesOf(client: Queryable, reportId: string): Promise<string[]> {
  const { rows } = await client.query<{ other: string }>(
    `UPDATE matches SET status = 'diabaikan'
      WHERE (lost_report_id = $1 OR found_report_id = $1) AND status <> 'diabaikan'
      RETURNING CASE WHEN lost_report_id = $1 THEN found_report_id ELSE lost_report_id END AS other`,
    [reportId],
  );
  return rows.map((r) => r.other);
}

/**
 * Hitung ulang semua pasangan untuk satu laporan dan upsert ke `matches`.
 * Mengembalikan id laporan yang statusnya perlu dihitung ulang (laporan ini + lawan-lawannya).
 */
export async function recomputeMatchesForReport(
  client: Queryable,
  reportId: string,
  ctx?: { config: MatchConfig; tree: LocationTree },
): Promise<string[]> {
  const { rows } = await client.query<MatchableRow>(`SELECT ${MATCHABLE_COLUMNS} FROM reports WHERE id = $1`, [reportId]);
  const r = rows[0];
  if (!r) return [];
  if (FINAL_STATUSES.includes(r.status)) return [r.id, ...(await retireMatchesOf(client, r.id))];

  const config = ctx?.config ?? (await loadMatchConfig(client));
  const tree = ctx?.tree ?? (await loadLocationTree(client));

  // Kandidat: lawan jenis, belum final, pelapor berbeda, dalam jendela waktu
  // (temuan paling lambat 1 hari sebelum kehilangan, paling jauh dateWindowDays sesudahnya).
  const windowSql =
    r.type === "lost"
      ? `occurred_date BETWEEN $3::date - 1 AND $3::date + $4::int`
      : `occurred_date BETWEEN $3::date - $4::int AND $3::date + 1`;
  const candidates = (
    await client.query<MatchableRow>(
      `SELECT ${MATCHABLE_COLUMNS} FROM reports
        WHERE type <> $1 AND status <> ALL($5) AND reporter_id <> $2 AND ${windowSql}`,
      [r.type, r.reporter_id, r.occurred_date, config.dateWindowDays, FINAL_STATUSES],
    )
  ).rows;

  const kept: string[] = [];
  for (const other of candidates) {
    const [lost, found] = r.type === "lost" ? [r, other] : [other, r];
    const result = scoreMatch(toInput(lost), toInput(found), config, tree);
    if (result.score < STORE_MIN_SCORE) continue;
    kept.push(other.id);
    // Status (ditinjau/diabaikan oleh admin) & flag notified dipertahankan saat dihitung ulang.
    await client.query(
      `INSERT INTO matches (lost_report_id, found_report_id, score, components, matched_attributes,
                            different_attributes, band, algorithm_version, computed_at)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, now())
       ON CONFLICT (lost_report_id, found_report_id) DO UPDATE SET
         score = EXCLUDED.score, components = EXCLUDED.components,
         matched_attributes = EXCLUDED.matched_attributes, different_attributes = EXCLUDED.different_attributes,
         band = EXCLUDED.band, algorithm_version = EXCLUDED.algorithm_version, computed_at = now()`,
      [
        lost.id,
        found.id,
        result.score,
        JSON.stringify(result.components),
        JSON.stringify(result.matchedAttributes),
        JSON.stringify(result.differentAttributes),
        result.band,
        ALGORITHM_VERSION,
      ],
    );
  }

  // Pasangan yang tidak relevan lagi: hapus bila belum pernah ditinjau admin.
  const stale = await client.query<{ other: string }>(
    `DELETE FROM matches
      WHERE (lost_report_id = $1 OR found_report_id = $1) AND status = 'baru'
        AND NOT (CASE WHEN lost_report_id = $1 THEN found_report_id ELSE lost_report_id END = ANY($2::bigint[]))
      RETURNING CASE WHEN lost_report_id = $1 THEN found_report_id ELSE lost_report_id END AS other`,
    [r.id, kept],
  );
  return [r.id, ...kept, ...stale.rows.map((s) => s.other)];
}

/**
 * Kirim notifikasi `match` untuk pasangan yang memenuhi syarat dan belum pernah dinotifikasi.
 * `reportIds` membatasi ke pasangan yang melibatkan laporan tertentu (null = semua).
 */
export async function notifyPendingMatches(
  client: Queryable,
  minScore: number,
  reportIds: string[] | null = null,
): Promise<number> {
  const { rows } = await client.query<{
    id: string;
    score: number;
    lost_kode: string;
    lost_name: string;
    lost_reporter: string;
    found_kode: string;
    found_name: string;
    found_reporter: string;
  }>(
    `SELECT m.id, m.score,
            l.kode AS lost_kode, l.name AS lost_name, l.reporter_id AS lost_reporter,
            f.kode AS found_kode, f.name AS found_name, f.reporter_id AS found_reporter
       FROM matches m
       JOIN reports l ON l.id = m.lost_report_id
       JOIN reports f ON f.id = m.found_report_id
      WHERE NOT m.notified AND m.status <> 'diabaikan' AND m.score >= $1
        AND l.status = ANY($2) AND f.status = ANY($2)
        AND ($3::bigint[] IS NULL OR m.lost_report_id = ANY($3) OR m.found_report_id = ANY($3))
      FOR UPDATE OF m`,
    [minScore, VERIFIED_ACTIVE_STATUSES, reportIds],
  );
  for (const m of rows) {
    await notify(
      m.lost_reporter,
      "match",
      `Kecocokan baru ${m.score}%`,
      `${m.found_name} (${m.found_kode}) mungkin cocok dengan laporan kehilanganmu. Skor hanya rekomendasi.`,
      { route: "item", refId: m.found_kode },
      client,
    );
    await notify(
      m.found_reporter,
      "match",
      `Kecocokan baru ${m.score}%`,
      `${m.lost_name} (${m.lost_kode}) mungkin cocok dengan barang temuanmu. Skor hanya rekomendasi.`,
      { route: "item", refId: m.lost_kode },
      client,
    );
    await client.query("UPDATE matches SET notified = true WHERE id = $1", [m.id]);
  }
  return rows.length;
}

/**
 * Status turunan sebuah laporan (hanya bila statusnya termasuk DERIVABLE_STATUSES), urutan prioritas:
 *   klaim selesai → selesai;
 *   klaim disetujui → terjadwal (ada serah terima terjadwal) / menunggu_pertemuan;
 *   klaim menunggu_verifikasi → proses_verifikasi;
 *   match ≥ minScore dengan laporan terverifikasi → potensi_cocok;
 *   selain itu status dasar (lost: aktif, found: menunggu_klaim, titipan: tersimpan_lnf).
 * "Klaim yang melibatkan laporan" = klaim dengan found_report_id ATAU lost_report_id laporan itu.
 * Perubahan dicatat di report_status_history (changed_by kosong = Sistem).
 */
export async function recomputeReportStatus(client: Queryable, reportId: string, minScore: number): Promise<ReportStatus | null> {
  const { rows } = await client.query<{
    id: string;
    type: "lost" | "found";
    source: "user" | "admin_titip";
    status: ReportStatus;
    done_claim: boolean;
    approved_claim: boolean;
    scheduled: boolean;
    open_claim: boolean;
    has_match: boolean;
  }>(
    `SELECT r.id, r.type, r.source, r.status,
            EXISTS (SELECT 1 FROM claims c WHERE c.status = 'selesai'
                      AND (c.found_report_id = r.id OR c.lost_report_id = r.id)) AS done_claim,
            EXISTS (SELECT 1 FROM claims c WHERE c.status = 'disetujui'
                      AND (c.found_report_id = r.id OR c.lost_report_id = r.id)) AS approved_claim,
            EXISTS (SELECT 1 FROM claims c JOIN handovers h ON h.claim_id = c.id
                     WHERE c.status = 'disetujui' AND h.status = 'terjadwal'
                       AND (c.found_report_id = r.id OR c.lost_report_id = r.id)) AS scheduled,
            EXISTS (SELECT 1 FROM claims c WHERE c.status = 'menunggu_verifikasi'
                      AND (c.found_report_id = r.id OR c.lost_report_id = r.id)) AS open_claim,
            EXISTS (SELECT 1 FROM matches m
                      JOIN reports o ON o.id = CASE WHEN m.lost_report_id = r.id THEN m.found_report_id ELSE m.lost_report_id END
                     WHERE (m.lost_report_id = r.id OR m.found_report_id = r.id)
                       AND m.status <> 'diabaikan' AND m.score >= $2 AND o.status = ANY($3)) AS has_match
       FROM reports r WHERE r.id = $1 FOR UPDATE OF r`,
    [reportId, minScore, VERIFIED_ACTIVE_STATUSES],
  );
  const r = rows[0];
  if (!r || !DERIVABLE_STATUSES.includes(r.status)) return null;
  const base: ReportStatus = r.type === "lost" ? "aktif" : r.source === "admin_titip" ? "tersimpan_lnf" : "menunggu_klaim";
  const target: ReportStatus = r.done_claim
    ? "selesai"
    : r.approved_claim
      ? r.scheduled
        ? "terjadwal"
        : "menunggu_pertemuan"
      : r.open_claim
        ? "proses_verifikasi"
        : r.has_match
          ? "potensi_cocok"
          : base;
  if (target === r.status) return null;
  const reason = r.done_claim || r.approved_claim || r.open_claim ? CLAIM_REASON : AUTO_REASON;
  await changeReportStatus(client, r, target, null, reason);
  return target;
}

/** Satu laporan berubah: hitung ulang pasangannya, notifikasi, lalu status turunan yang terdampak. */
export async function processReportChange(client: Queryable, reportId: string): Promise<void> {
  const config = await loadMatchConfig(client);
  const tree = await loadLocationTree(client);
  const affected = await recomputeMatchesForReport(client, reportId, { config, tree });
  await notifyPendingMatches(client, config.minScore, affected);
  for (const id of sortIds(affected)) await recomputeReportStatus(client, id, config.minScore);
}

export interface RecomputeAllResult {
  reports: number;
  matches: number;
  notified: number;
  statusChanges: number;
}

/**
 * Hitung ulang semua pasangan (setelah ubah match_config, seed, atau `npm run matches:recompute`).
 * `notify:false` menandai pasangan yang memenuhi syarat sebagai sudah dinotifikasi tanpa mengirim apa pun
 * (dipakai seed agar data demo tidak memicu notifikasi baru).
 */
export async function recomputeAllMatches(client: Queryable, opts: { notify: boolean }): Promise<RecomputeAllResult> {
  const config = await loadMatchConfig(client);
  const tree = await loadLocationTree(client);

  await client.query(
    `UPDATE matches m SET status = 'diabaikan'
       FROM reports l, reports f
      WHERE l.id = m.lost_report_id AND f.id = m.found_report_id AND m.status <> 'diabaikan'
        AND (l.status = ANY($1) OR f.status = ANY($1))`,
    [FINAL_STATUSES],
  );
  // Setiap pasangan punya sisi lost → cukup iterasi laporan lost yang belum final.
  const lostIds = (
    await client.query<{ id: string }>("SELECT id FROM reports WHERE type = 'lost' AND status <> ALL($1) ORDER BY id", [
      FINAL_STATUSES,
    ])
  ).rows.map((r) => r.id);
  for (const id of lostIds) await recomputeMatchesForReport(client, id, { config, tree });

  let notified = 0;
  if (opts.notify) {
    notified = await notifyPendingMatches(client, config.minScore);
  } else {
    await client.query(
      `UPDATE matches m SET notified = true FROM reports l, reports f
        WHERE l.id = m.lost_report_id AND f.id = m.found_report_id AND NOT m.notified
          AND m.status <> 'diabaikan' AND m.score >= $1 AND l.status = ANY($2) AND f.status = ANY($2)`,
      [config.minScore, VERIFIED_ACTIVE_STATUSES],
    );
  }

  let statusChanges = 0;
  const derivable = (
    await client.query<{ id: string }>("SELECT id FROM reports WHERE status = ANY($1) ORDER BY id", [DERIVABLE_STATUSES])
  ).rows;
  for (const { id } of derivable) {
    if (await recomputeReportStatus(client, id, config.minScore)) statusChanges++;
  }

  const count = await client.query<{ n: string }>("SELECT count(*) AS n FROM matches WHERE status <> 'diabaikan'");
  return { reports: lostIds.length, matches: Number(count.rows[0]?.n ?? 0), notified, statusChanges };
}

/** Kunci advisory supaya proses matching tidak berjalan paralel (mencegah notifikasi ganda). */
export const MATCHING_LOCK_KEY = 727275;
