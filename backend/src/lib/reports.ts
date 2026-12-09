import { z } from "zod";
import { query, queryOne, type Queryable } from "./db";
import { dateLabel, shortTime, todayWib } from "./format";
import { notFound, unprocessable } from "./http";
import { adminCanManageLocation } from "./locations";
import {
  COLORS,
  CONDITION,
  CLAIM_STATUS,
  PUBLIC_REPORT_STATUSES,
  REPORT_STATUS,
  labelOf,
  type ColorCode,
  type ReportStatus,
} from "./status";
import { fileUrl } from "./uploads";
import { initialsOf, publicName, type UserRow } from "./users";

// ---------------------------------------------------------------------------
// Aturan status (backend-design §4.1)
// ---------------------------------------------------------------------------
export const EDITABLE_STATUSES: ReportStatus[] = ["menunggu_verifikasi", "aktif", "menunggu_klaim", "potensi_cocok"];
/** Pelapor boleh membatalkan sebelum menunggu_pertemuan. */
export const CANCELLABLE_STATUSES: ReportStatus[] = [
  "menunggu_verifikasi",
  "aktif",
  "menunggu_klaim",
  "tersimpan_lnf",
  "potensi_cocok",
  "proses_verifikasi",
];
/** Admin boleh menolak selama belum ada klaim disetujui. */
export const REJECTABLE_STATUSES: ReportStatus[] = [
  "menunggu_verifikasi",
  "aktif",
  "menunggu_klaim",
  "potensi_cocok",
  "proses_verifikasi",
];
/** Laporan found yang masih bisa diklaim (klaim ke-2 dst. memicu sengketa). */
export const CLAIMABLE_STATUSES: ReportStatus[] = ["menunggu_klaim", "tersimpan_lnf", "potensi_cocok", "proses_verifikasi"];

export const isPublicStatus = (s: string) => (PUBLIC_REPORT_STATUSES as string[]).includes(s);

/** Status setelah diverifikasi admin: lost → aktif, found → menunggu_klaim. */
export const verifiedStatusFor = (type: "lost" | "found"): ReportStatus => (type === "lost" ? "aktif" : "menunggu_klaim");

export const REPORT_KODE_RE = /^TMU-\d{1,9}$/;

// ---------------------------------------------------------------------------
// Query
// ---------------------------------------------------------------------------
export interface ReportRow {
  id: string;
  kode: string;
  type: "lost" | "found";
  source: "user" | "admin_titip";
  reporter_id: string;
  created_by_id: string;
  name: string;
  category_id: string;
  color_code: ColorCode;
  color_other: string | null;
  location_id: string;
  location_text: string | null;
  occurred_date: string;
  occurred_time: string | null;
  description: string;
  ciri_khusus: string | null;
  nomor_seri: string | null;
  additional_info: string | null;
  condition: keyof typeof CONDITION | null;
  image_upload_id: string | null;
  status: ReportStatus;
  admin_notes: string | null;
  depositor_name: string | null;
  depositor_nim_nip: string | null;
  depositor_phone: string | null;
  reject_reason: string | null;
  verified_at: Date | null;
  verified_by_id: string | null;
  created_at: Date;
  updated_at: Date;
  // join
  category_name: string;
  location_name: string;
  reporter_name: string;
  reporter_faculty: string | null;
  reporter_nim_nip: string;
  created_by_name: string;
  created_by_role: "user" | "admin";
  verified_by_name: string | null;
  image_key: string | null;
  inventory_kode: string | null;
  inventory_location_id: string | null;
  is_saved: boolean;
  match_score: number | null;
  total_count?: string;
}

/**
 * Skor match tertinggi yang RELEVAN bagi penonton ($1), null bila tidak ada yang ≥ minScore:
 *  - laporan milik penonton: match dengan laporan lawan yang sudah terverifikasi;
 *  - laporan orang lain: match dengan laporan milik penonton sendiri;
 *  - admin: match apa pun.
 * Match `diabaikan` dan laporan lawan yang final tidak dihitung.
 */
const MATCH_SCORE_SQL = `(
  SELECT max(m.score)::int FROM matches m
    JOIN reports o ON o.id = CASE WHEN m.lost_report_id = r.id THEN m.found_report_id ELSE m.lost_report_id END
   WHERE (m.lost_report_id = r.id OR m.found_report_id = r.id)
     AND m.status <> 'diabaikan'
     AND m.score >= (SELECT min_score FROM match_config WHERE id = 1)
     AND o.status NOT IN ('selesai', 'ditolak', 'dibatalkan')
     AND (   (r.reporter_id = $1 AND o.status <> 'menunggu_verifikasi')
          OR (o.reporter_id = $1 AND r.reporter_id <> $1)
          OR EXISTS (SELECT 1 FROM users ua WHERE ua.id = $1 AND ua.role = 'admin')))`;

/**
 * SELECT laporan + data join. `$1` selalu id penonton (untuk is_saved).
 * Tidak pernah dipakai untuk mencari di ciri_khusus/nomor_seri.
 */
export const REPORT_SELECT = `
  SELECT r.*,
         c.name  AS category_name,
         l.name  AS location_name,
         u.name  AS reporter_name,
         u.faculty AS reporter_faculty,
         u.nim_nip AS reporter_nim_nip,
         cb.name AS created_by_name,
         cb.role AS created_by_role,
         vb.name AS verified_by_name,
         up.file_key AS image_key,
         inv.kode AS inventory_kode,
         inv.location_id AS inventory_location_id,
         EXISTS (SELECT 1 FROM saved_items s WHERE s.report_id = r.id AND s.user_id = $1) AS is_saved,
         ${MATCH_SCORE_SQL} AS match_score
    FROM reports r
    JOIN categories c ON c.id = r.category_id
    JOIN locations  l ON l.id = r.location_id
    JOIN users      u ON u.id = r.reporter_id
    JOIN users     cb ON cb.id = r.created_by_id
    LEFT JOIN users vb ON vb.id = r.verified_by_id
    LEFT JOIN uploads up ON up.id = r.image_upload_id
    LEFT JOIN inventory_items inv ON inv.report_id = r.id`;

export async function findReportByKode(
  kode: string,
  viewer: UserRow,
  client?: Queryable,
  forUpdate = false,
): Promise<ReportRow | null> {
  if (!REPORT_KODE_RE.test(kode)) return null;
  return queryOne<ReportRow>(
    `${REPORT_SELECT} WHERE r.kode = $2${forUpdate ? " FOR UPDATE OF r" : ""}`,
    [viewer.id, kode],
    client,
  );
}

/** Ambil beberapa laporan berdasarkan id internal (tanpa cek visibilitas). */
export async function findReportsByIds(ids: string[], viewer: UserRow, client?: Queryable): Promise<Map<string, ReportRow>> {
  if (ids.length === 0) return new Map();
  const rows = await query<ReportRow>(`${REPORT_SELECT} WHERE r.id = ANY($2::bigint[])`, [viewer.id, ids], client);
  return new Map(rows.map((r) => [r.id, r]));
}

/** Laporan boleh dilihat: status publik, atau penonton = pelapor, atau admin. */
export function canView(viewer: UserRow, r: Pick<ReportRow, "status" | "reporter_id">): boolean {
  return isPublicStatus(r.status) || r.reporter_id === viewer.id || viewer.role === "admin";
}

/** Ambil laporan yang boleh dilihat penonton; selain itu 404 (tidak membocorkan keberadaan). */
export async function getVisibleReport(kode: string, viewer: UserRow, client?: Queryable): Promise<ReportRow> {
  const r = await findReportByKode(kode, viewer, client);
  if (!r || !canView(viewer, r)) throw notFound("Laporan tidak ditemukan.");
  return r;
}

/** Lokasi penentu wilayah admin: lokasi simpan untuk barang fisik, selain itu lokasi kejadian. */
export function scopeLocationOf(r: Pick<ReportRow, "location_id" | "inventory_location_id">): string {
  return r.inventory_location_id ?? r.location_id;
}

export function adminCanManageReport(admin: UserRow, r: ReportRow, client?: Queryable): Promise<boolean> {
  return adminCanManageLocation(admin, scopeLocationOf(r), client);
}

// ---------------------------------------------------------------------------
// Serializer
// ---------------------------------------------------------------------------
function colorLabel(r: Pick<ReportRow, "color_code" | "color_other">): string {
  return r.color_code === "lainnya" ? (r.color_other ?? "Lainnya") : COLORS[r.color_code];
}

function ownerName(r: ReportRow, viewer: UserRow): string {
  if (r.source === "admin_titip") return viewer.role === "admin" ? r.reporter_name : "Admin L&F";
  if (viewer.role === "admin" || viewer.id === r.reporter_id) return r.reporter_name;
  return publicName(r.reporter_name);
}

/** Bentuk `Report` (api-contract §1.1). Tidak pernah memuat ciri_khusus/nomor_seri.
 *  `searchScore` = relevansi pencarian deskripsi 0–100 (null di luar endpoint pencarian).
 *  `canEdit`/`canCancel` juga disertakan sejak patch ini supaya daftar `Laporan`
 *  (GET /me/reports, /reports, /reports/recommendations) bisa menampilkan tombol
 *  Edit/Batalkan tanpa harus membuka detail — flag gerbang tetap dihitung di server. */
export function toReportDto(r: ReportRow, viewer: UserRow, searchScore: number | null = null) {
  const isAdmin = viewer.role === "admin";
  const isReporter = r.reporter_id === viewer.id;
  return {
    id: r.kode,
    type: r.type,
    name: r.name,
    category: r.category_name,
    color: colorLabel(r),
    location: r.location_name,
    date: dateLabel(r.occurred_date, r.occurred_time),
    description: r.description,
    status: r.status,
    statusLabel: labelOf(REPORT_STATUS, r.status),
    score: r.match_score ?? null,
    image: fileUrl(r.image_key),
    owner: ownerName(r, viewer),
    source: r.source,
    inventoryId: r.inventory_kode,
    adminNotes: isAdmin ? r.admin_notes : null,

    categoryId: Number(r.category_id),
    colorCode: r.color_code,
    locationId: Number(r.location_id),
    occurredDate: r.occurred_date,
    occurredTime: shortTime(r.occurred_time),
    createdAt: r.created_at.toISOString(),
    isMine: r.reporter_id === viewer.id,
    isSaved: r.is_saved,
    searchScore,
    canEdit: isReporter && EDITABLE_STATUSES.includes(r.status),
    canCancel: isReporter && CANCELLABLE_STATUSES.includes(r.status),
  };
}

interface ClaimContext {
  hasApproved: boolean;
  openCount: number;
  mine: { kode: string; status: string; conversation_id: string | null } | null;
}

async function claimContext(reportId: string, viewer: UserRow, client?: Queryable): Promise<ClaimContext> {
  const agg = await queryOne<{ approved: boolean; open_count: string }>(
    `SELECT bool_or(status = 'disetujui') AS approved,
            count(*) FILTER (WHERE status = 'menunggu_verifikasi') AS open_count
       FROM claims WHERE found_report_id = $1`,
    [reportId],
    client,
  );
  const mine = await queryOne<{ kode: string; status: string; conversation_id: string | null }>(
    `SELECT cl.kode, cl.status, cv.id AS conversation_id
       FROM claims cl LEFT JOIN conversations cv ON cv.claim_id = cl.id
      WHERE cl.found_report_id = $1 AND cl.claimant_id = $2
      ORDER BY cl.created_at DESC LIMIT 1`,
    [reportId, viewer.id],
    client,
  );
  return { hasApproved: agg?.approved ?? false, openCount: Number(agg?.open_count ?? 0), mine };
}

/** Bentuk `ReportDetail` (api-contract §1.2) dengan aturan privasi & flag aksi dihitung server. */
export async function toReportDetailDto(r: ReportRow, viewer: UserRow, client?: Queryable) {
  const base = toReportDto(r, viewer);
  const isAdmin = viewer.role === "admin";
  const isReporter = r.reporter_id === viewer.id;
  const privileged = isAdmin || isReporter;
  const claims = await claimContext(r.id, viewer, client);
  const myOpenClaim = claims.mine && ["menunggu_verifikasi", "disetujui"].includes(claims.mine.status);

  const detail: Record<string, unknown> = {
    ...base,
    locationText: r.location_text,
    additionalInfo: r.additional_info,
    condition: r.condition,
    conditionLabel: labelOf(CONDITION, r.condition),
    reporter: {
      name: privileged ? r.reporter_name : r.source === "admin_titip" ? "Admin L&F" : publicName(r.reporter_name),
      initials: r.source === "admin_titip" && !isAdmin ? "LF" : initialsOf(r.reporter_name),
      affiliation: r.source === "admin_titip" && !isAdmin ? "Petugas Lost & Found" : r.reporter_faculty,
      verified: true,
    },
    canEdit: isReporter && EDITABLE_STATUSES.includes(r.status),
    canCancel: isReporter && CANCELLABLE_STATUSES.includes(r.status),
    canClaim:
      r.type === "found" &&
      !isReporter &&
      !isAdmin &&
      CLAIMABLE_STATUSES.includes(r.status) &&
      !claims.hasApproved &&
      !myOpenClaim,
    myClaim: claims.mine
      ? {
          id: claims.mine.kode,
          status: claims.mine.status,
          statusLabel: labelOf(CLAIM_STATUS, claims.mine.status),
          conversationId: claims.mine.conversation_id,
        }
      : null,
  };
  if (privileged) {
    // Key sensitif HANYA ada untuk pelapor & admin (untuk lainnya key dihilangkan, bukan null).
    detail.ciriKhusus = r.ciri_khusus;
    detail.nomorSeri = r.nomor_seri;
    detail.openClaimsCount = claims.openCount;
  }
  if (isAdmin) {
    detail.canManage = await adminCanManageReport(viewer, r, client);
    detail.reporter = {
      ...(detail.reporter as object),
      id: Number(r.reporter_id),
      nimNip: r.reporter_nim_nip,
      name: r.reporter_name,
    };
    detail.createdBy = { id: Number(r.created_by_id), name: r.created_by_name };
    detail.depositor =
      r.depositor_name || r.depositor_nim_nip || r.depositor_phone
        ? { name: r.depositor_name, nimNip: r.depositor_nim_nip, phone: r.depositor_phone }
        : null;
    detail.rejectReason = r.reject_reason;
    detail.verifiedAt = r.verified_at?.toISOString() ?? null;
    detail.verifiedBy = r.verified_by_name;
  }
  return detail;
}

// ---------------------------------------------------------------------------
// Validasi input laporan
// ---------------------------------------------------------------------------
const COLOR_CODES = Object.keys(COLORS) as [ColorCode, ...ColorCode[]];
const CONDITIONS = Object.keys(CONDITION) as [keyof typeof CONDITION, ...(keyof typeof CONDITION)[]];
const optText = (max: number) => z.string().trim().max(max).nullable().optional();

export const ReportFieldsSchema = z.object({
  name: z.string().trim().min(2, "Nama barang minimal 2 karakter.").max(120),
  categoryId: z.number().int().positive(),
  colorCode: z.enum(COLOR_CODES, { error: "Warna tidak dikenal." }),
  colorOther: optText(40),
  locationId: z.number().int().positive(),
  locationText: optText(200),
  occurredDate: z.iso.date("Format tanggal YYYY-MM-DD."),
  occurredTime: z
    .string()
    .regex(/^([01]\d|2[0-3]):[0-5]\d$/, "Format waktu HH:mm.")
    .nullable()
    .optional(),
  description: z.string().trim().min(5, "Deskripsi minimal 5 karakter.").max(2000),
  ciriKhusus: optText(1000),
  nomorSeri: optText(100),
  additionalInfo: optText(1000),
  condition: z.enum(CONDITIONS).nullable().optional(),
  imageUploadId: z.number().int().positive().nullable().optional(),
});

export const CreateReportSchema = ReportFieldsSchema.extend({
  type: z.enum(["lost", "found"], { error: "Jenis laporan harus lost atau found." }),
}).strict();

export const PatchReportSchema = ReportFieldsSchema.partial().strict();

export type ReportInput = z.infer<typeof ReportFieldsSchema> & { type: "lost" | "found" };

type Issue = { path: string; code: string; message: string };

/**
 * Aturan lintas-field & referensi DB, dijalankan pada data gabungan (create, atau existing + patch).
 * `changed` = field yang dikirim klien (untuk PATCH referensi hanya dicek bila berubah).
 */
export async function validateReportInput(
  input: ReportInput,
  viewer: UserRow,
  changed: Set<string>,
  client?: Queryable,
): Promise<void> {
  const issues: Issue[] = [];
  const add = (path: string, message: string, code = "custom") => issues.push({ path, code, message });

  if (input.colorCode === "lainnya" && !input.colorOther) add("colorOther", "Isi warna bila memilih Lainnya.");
  if (input.occurredDate > todayWib()) add("occurredDate", "Tanggal kejadian tidak boleh di masa depan.");
  if (input.type === "found") {
    if (!input.condition) add("condition", "Kondisi barang wajib untuk laporan temuan.");
    if (!input.ciriKhusus) add("ciriKhusus", "Ciri khusus wajib untuk laporan temuan dan hanya terlihat oleh penemu dan admin.");
    if (!input.imageUploadId) add("imageUploadId", "Foto wajib untuk laporan temuan.");
  }

  if (changed.has("categoryId")) {
    const ok = await queryOne("SELECT 1 FROM categories WHERE id = $1 AND active", [input.categoryId], client);
    if (!ok) add("categoryId", "Kategori tidak ditemukan atau nonaktif.");
  }
  if (changed.has("locationId")) {
    const ok = await queryOne("SELECT 1 FROM locations WHERE id = $1 AND active", [input.locationId], client);
    if (!ok) add("locationId", "Lokasi tidak ditemukan.");
  }
  if (changed.has("imageUploadId") && input.imageUploadId) {
    const up = await queryOne<{ owner_id: string; purpose: string }>(
      "SELECT owner_id, purpose FROM uploads WHERE id = $1",
      [input.imageUploadId],
      client,
    );
    if (!up || up.owner_id !== viewer.id || up.purpose !== "report") {
      add("imageUploadId", "Foto tidak ditemukan. Unggah ulang dengan purpose=report.");
    }
  }
  if (issues.length > 0) throw unprocessable("Data yang dikirim tidak valid.", { issues });
}

/** Normalisasi nilai sebelum disimpan. */
export function normalizeReportInput(input: ReportInput) {
  return {
    ...input,
    colorOther: input.colorCode === "lainnya" ? (input.colorOther ?? null) : null,
    condition: input.condition ?? null,
    locationText: input.locationText || null,
    occurredTime: input.occurredTime ?? null,
    ciriKhusus: input.ciriKhusus || null,
    nomorSeri: input.nomorSeri || null,
    additionalInfo: input.additionalInfo || null,
    imageUploadId: input.imageUploadId ?? null,
  };
}

// ---------------------------------------------------------------------------
// Perubahan status (selalu tercatat di report_status_history)
// ---------------------------------------------------------------------------
export async function changeReportStatus(
  client: Queryable,
  report: Pick<ReportRow, "id" | "status">,
  to: ReportStatus,
  changedById: string | null,
  reason: string | null = null,
  extraSet: Record<string, unknown> = {},
): Promise<void> {
  const cols = Object.keys(extraSet);
  const params: unknown[] = [to, report.id, ...cols.map((k) => extraSet[k])];
  const sets = ["status = $1", ...cols.map((k, i) => `${k} = $${i + 3}`)];
  await client.query(`UPDATE reports SET ${sets.join(", ")} WHERE id = $2`, params);
  await client.query(
    `INSERT INTO report_status_history (report_id, from_status, to_status, changed_by_id, reason)
     VALUES ($1, $2, $3, $4, $5)`,
    [report.id, report.status, to, changedById, reason],
  );
}

/** Batalkan klaim terbuka pada laporan found (dipakai saat laporan dibatalkan/ditolak). */
export async function cancelOpenClaims(client: Queryable, reportId: string): Promise<{ claimant_id: string; kode: string }[]> {
  return (
    await client.query<{ claimant_id: string; kode: string }>(
      `UPDATE claims SET status = 'dibatalkan', review_note = COALESCE(review_note, 'Laporan ditutup.')
        WHERE found_report_id = $1 AND status = 'menunggu_verifikasi'
        RETURNING claimant_id, kode`,
      [reportId],
    )
  ).rows;
}

export async function listReportRows(where: string, params: unknown[], tail: string): Promise<ReportRow[]> {
  return query<ReportRow>(`${REPORT_SELECT} WHERE ${where} ${tail}`, params);
}
