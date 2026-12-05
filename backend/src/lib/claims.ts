import { query, queryOne, type Queryable } from "./db";
import { adminCanManageLocation } from "./locations";
import { findReportsByIds, toReportDto } from "./reports";
import { CLAIM_STATUS, labelOf, type ClaimStatus, type ReportStatus } from "./status";
import { fileUrl } from "./uploads";
import { initialsOf, publicName, type UserRow } from "./users";

export const CLAIM_KODE_RE = /^KLM-\d{1,9}$/;

export interface ClaimRow {
  id: string;
  kode: string;
  found_report_id: string;
  lost_report_id: string | null;
  claimant_id: string;
  holder_id: string;
  match_id: string | null;
  proof_text: string;
  ciri_answer: string;
  proof_upload_ids: string[];
  status: ClaimStatus;
  disputed: boolean;
  reviewed_by_id: string | null;
  review_note: string | null;
  reviewed_at: Date | null;
  created_at: Date;
  // join
  found_kode: string;
  found_source: "user" | "admin_titip";
  found_status: ReportStatus;
  found_reporter_id: string;
  found_ciri_khusus: string | null;
  scope_location_id: string;
  claimant_name: string;
  claimant_faculty: string | null;
  claimant_nim_nip: string;
  conversation_id: string | null;
  match_score: number | null;
  approved_other: boolean; // ada klaim LAIN yang disetujui pada laporan yang sama
}

const CLAIM_SELECT = `
  SELECT cl.*,
         f.kode AS found_kode, f.source AS found_source, f.status AS found_status, f.reporter_id AS found_reporter_id,
         f.ciri_khusus AS found_ciri_khusus,
         COALESCE(inv.location_id, f.location_id) AS scope_location_id,
         u.name AS claimant_name, u.faculty AS claimant_faculty, u.nim_nip AS claimant_nim_nip,
         cv.id AS conversation_id,
         COALESCE(
           (SELECT m.score FROM matches m WHERE m.lost_report_id = cl.lost_report_id AND m.found_report_id = cl.found_report_id),
           (SELECT m.score FROM matches m WHERE m.id = cl.match_id)
         )::int AS match_score,
         EXISTS (SELECT 1 FROM claims o WHERE o.found_report_id = cl.found_report_id
                   AND o.id <> cl.id AND o.status = 'disetujui') AS approved_other
    FROM claims cl
    JOIN reports f ON f.id = cl.found_report_id
    LEFT JOIN inventory_items inv ON inv.report_id = f.id
    JOIN users u ON u.id = cl.claimant_id
    LEFT JOIN conversations cv ON cv.claim_id = cl.id`;

export function findClaimByKode(kode: string, client?: Queryable, forUpdate = false): Promise<ClaimRow | null> {
  if (!CLAIM_KODE_RE.test(kode)) return Promise.resolve(null);
  return queryOne<ClaimRow>(`${CLAIM_SELECT} WHERE cl.kode = $1${forUpdate ? " FOR UPDATE OF cl" : ""}`, [kode], client);
}

export function findClaimById(id: string, client?: Queryable): Promise<ClaimRow | null> {
  return queryOne<ClaimRow>(`${CLAIM_SELECT} WHERE cl.id = $1`, [id], client);
}

export function listClaimRows(where: string, params: unknown[], tail: string): Promise<ClaimRow[]> {
  return query<ClaimRow>(`${CLAIM_SELECT} WHERE ${where} ${tail}`, params);
}

/** Verifikator: admin wilayah untuk barang titipan atau saat sengketa; selain itu penemu. */
export function verifierOf(c: Pick<ClaimRow, "found_source" | "disputed">): "penemu" | "admin" {
  return c.found_source === "admin_titip" || c.disputed ? "admin" : "penemu";
}

/**
 * Boleh memutuskan (approve/reject) klaim ini? Hanya klaim menunggu_verifikasi.
 * Penemu: bila verifikator = penemu. Admin: bila verifikator = admin DAN berwenang atas wilayah barang.
 */
export async function canDecide(viewer: UserRow, c: ClaimRow, client?: Queryable): Promise<boolean> {
  if (c.status !== "menunggu_verifikasi") return false;
  if (verifierOf(c) === "penemu") return viewer.id === c.holder_id;
  return viewer.role === "admin" && (await adminCanManageLocation(viewer, c.scope_location_id, client));
}

/** Siapa yang boleh membuka klaim: pengklaim, holder, admin. */
export function canViewClaim(viewer: UserRow, c: ClaimRow): boolean {
  return viewer.role === "admin" || viewer.id === c.claimant_id || viewer.id === c.holder_id;
}

/** Hitung ulang flag sengketa: > 1 klaim terbuka → semua klaim terbuka disputed; selain itu false. */
export async function refreshDisputed(client: Queryable, foundReportId: string): Promise<boolean> {
  const { rows } = await client.query<{ n: string }>(
    "SELECT count(*) AS n FROM claims WHERE found_report_id = $1 AND status = 'menunggu_verifikasi'",
    [foundReportId],
  );
  const disputed = Number(rows[0]?.n ?? 0) > 1;
  await client.query(
    "UPDATE claims SET disputed = $2 WHERE found_report_id = $1 AND status = 'menunggu_verifikasi' AND disputed <> $2",
    [foundReportId, disputed],
  );
  return disputed;
}

/**
 * Bentuk `Claim` (api-contract §1.8) dengan aturan field sensitif:
 *  - proofText/ciriAnswer/proofImages: pengklaim, verifikator, admin;
 *  - referenceCiriKhusus: HANYA verifikator & admin (tidak pernah pengklaim);
 *  - nama pengklaim untuk penemu disamarkan sampai klaim disetujui.
 */
export async function toClaimDtos(rows: ClaimRow[], viewer: UserRow, client?: Queryable) {
  const ids = [...new Set(rows.flatMap((c) => [c.found_report_id, c.lost_report_id].filter((x): x is string => !!x)))];
  const reports = await findReportsByIds(ids, viewer, client);
  const out = [];
  for (const c of rows) {
    const isAdmin = viewer.role === "admin";
    const isClaimant = viewer.id === c.claimant_id;
    const isHolder = viewer.id === c.holder_id;
    const verifier = verifierOf(c);
    // Penemu berperan sebagai verifikator hanya bila bukan sengketa & bukan barang titipan.
    const isVerifierParty = isAdmin || (isHolder && verifier === "penemu" && !isClaimant);
    const seesProof = isClaimant || isVerifierParty;
    const revealed = c.status === "disetujui" || c.status === "selesai";
    const showFullName = isClaimant || isAdmin || revealed;
    const found = reports.get(c.found_report_id);
    const lost = c.lost_report_id ? reports.get(c.lost_report_id) : undefined;
    const proofKeys =
      seesProof && c.proof_upload_ids.length
        ? (await query<{ file_key: string }>("SELECT file_key FROM uploads WHERE id = ANY($1::bigint[]) ORDER BY id", [c.proof_upload_ids], client)).map(
            (u) => fileUrl(u.file_key)!,
          )
        : [];

    const dto: Record<string, unknown> = {
      id: c.kode,
      status: c.status,
      statusLabel: labelOf(CLAIM_STATUS, c.status),
      foundReport: found ? toReportDto(found, viewer) : null,
      lostReport: lost ? toReportDto(lost, viewer) : null,
      claimant: {
        name: showFullName ? c.claimant_name : publicName(c.claimant_name),
        initials: initialsOf(c.claimant_name),
        affiliation: c.claimant_faculty,
      },
      matchScore: c.match_score,
      verifier,
      disputed: c.disputed,
      onHold: c.status === "menunggu_verifikasi" && c.approved_other,
      canReview: (await canDecide(viewer, c, client)) && !isClaimant,
      canCancel: isClaimant && (c.status === "menunggu_verifikasi" || c.status === "disetujui"),
      reviewNote: c.review_note,
      conversationId: c.conversation_id,
      createdAt: c.created_at.toISOString(),
      reviewedAt: c.reviewed_at?.toISOString() ?? null,
    };
    if (seesProof) {
      dto.proofText = c.proof_text;
      dto.ciriAnswer = c.ciri_answer;
      dto.proofImages = proofKeys;
    }
    // Kunci pembanding hanya untuk verifikator & admin — TIDAK PERNAH untuk pengklaim.
    if (isVerifierParty && !isClaimant) dto.referenceCiriKhusus = c.found_ciri_khusus;
    if (isAdmin) dto.claimant = { ...(dto.claimant as object), nimNip: c.claimant_nim_nip };
    out.push(dto);
  }
  return out;
}

export async function toClaimDto(row: ClaimRow, viewer: UserRow, client?: Queryable) {
  return (await toClaimDtos([row], viewer, client))[0]!;
}
