import { queryOne, type Queryable } from "../db";
import { findReportsByIds, toReportDto } from "../reports";
import { MATCH_BAND, MATCH_STATUS, labelOf } from "../status";
import type { UserRow } from "../users";
import { VERIFIED_ACTIVE_STATUSES, type StoredMatchConfig } from "./engine";

export interface MatchRow {
  id: string;
  lost_report_id: string;
  found_report_id: string;
  score: number;
  components: Record<string, unknown>;
  matched_attributes: string[];
  different_attributes: string[];
  band: "tinggi" | "tinjau" | "rendah";
  status: "baru" | "ditinjau" | "diabaikan";
  notified: boolean;
  computed_at: Date;
  total_count?: string;
}

export const MATCH_DISCLAIMER = "Skor kecocokan adalah rekomendasi sistem, bukan bukti kepemilikan.";

/**
 * Syarat SQL agar match `m` boleh dilihat user `$uid`: user adalah pelapor salah satu sisi,
 * laporan LAWAN sudah terverifikasi & belum final, match tidak diabaikan, skor ≥ minScore.
 * (Laporan milik user sendiri boleh masih menunggu_verifikasi — keputusan 7.)
 */
export function userMatchVisibilitySql(uid: string, verified: string, minScore: string): string {
  return `m.status <> 'diabaikan' AND m.score >= ${minScore} AND (
            (l.reporter_id = ${uid} AND f.status = ANY(${verified}))
         OR (f.reporter_id = ${uid} AND l.status = ANY(${verified})))`;
}

export async function findMatchById(id: string, client?: Queryable): Promise<MatchRow | null> {
  if (!/^\d{1,18}$/.test(id)) return null;
  return queryOne<MatchRow>("SELECT * FROM matches WHERE id = $1", [id], client);
}

/** Apakah user (non-admin) boleh melihat match ini. */
export async function userCanSeeMatch(user: UserRow, m: MatchRow, minScore: number): Promise<boolean> {
  const row = await queryOne(
    `SELECT 1 FROM matches m JOIN reports l ON l.id = m.lost_report_id JOIN reports f ON f.id = m.found_report_id
      WHERE m.id = $1 AND ${userMatchVisibilitySql("$2", "$3", "$4")}`,
    [m.id, user.id, VERIFIED_ACTIVE_STATUSES, minScore],
  );
  return row != null;
}

/** Bentuk `Match` (api-contract §1.7). Laporan diserialisasi sebagai `Report` (tanpa ciri khusus). */
export async function toMatchDtos(rows: MatchRow[], viewer: UserRow) {
  const ids = [...new Set(rows.flatMap((m) => [m.lost_report_id, m.found_report_id]))];
  const reports = await findReportsByIds(ids, viewer);
  return rows.map((m) => {
    const lost = reports.get(m.lost_report_id);
    const found = reports.get(m.found_report_id);
    const c = m.components as Record<string, unknown>;
    return {
      id: Number(m.id),
      score: m.score,
      band: m.band,
      bandLabel: labelOf(MATCH_BAND, m.band),
      status: m.status,
      statusLabel: labelOf(MATCH_STATUS, m.status),
      components: {
        semantic: (c.semantic as number | null) ?? null,
        attribute: (c.attribute as number | null) ?? null,
        visual: (c.visual as number | null) ?? null,
        location: (c.location as number | null) ?? null,
        time: (c.time as number | null) ?? null,
        semanticMethod: (c.semanticMethod as string | undefined) ?? "lexical",
      },
      matchedAttributes: m.matched_attributes,
      differentAttributes: m.different_attributes,
      lost: lost ? toReportDto(lost, viewer) : null,
      found: found ? toReportDto(found, viewer) : null,
      computedAt: m.computed_at.toISOString(),
      disclaimer: MATCH_DISCLAIMER,
    };
  });
}

export async function toMatchDto(row: MatchRow, viewer: UserRow) {
  return (await toMatchDtos([row], viewer))[0]!;
}

export function toMatchConfigDto(c: StoredMatchConfig) {
  return {
    minScore: c.minScore,
    highScore: c.highScore,
    weights: c.weights,
    dateWindowDays: c.dateWindowDays,
    updatedBy: c.updatedByName,
    updatedAt: c.updatedAt.toISOString(),
  };
}

