import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { VERIFIED_ACTIVE_STATUSES } from "@/lib/matching/engine";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { REPORT_SELECT, toReportDto, type ReportRow } from "@/lib/reports";

/**
 * GET /api/reports/recommendations — laporan ORANG LAIN yang cocok (≥ minScore) dengan laporan
 * milik penonton, urut skor. Hanya laporan terverifikasi & belum final.
 */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const p = parseQuery(req, PaginationSchema);
  const rows = await query<ReportRow>(
    `SELECT t.*, count(*) OVER () AS total_count FROM (
       ${REPORT_SELECT} WHERE r.reporter_id <> $1 AND r.status = ANY($2)
     ) t
     WHERE t.match_score IS NOT NULL
     ORDER BY t.match_score DESC, t.created_at DESC
     LIMIT $3 OFFSET $4`,
    [viewer.id, VERIFIED_ACTIVE_STATUSES, p.limit, offsetOf(p)],
  );
  return ok(paged(rows.map((r) => toReportDto(r, viewer)), p, Number(rows[0]?.total_count ?? 0)));
});
