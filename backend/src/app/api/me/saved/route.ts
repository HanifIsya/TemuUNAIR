import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { REPORT_SELECT, toReportDto, type ReportRow } from "@/lib/reports";
import { PUBLIC_REPORT_STATUSES } from "@/lib/status";

/** GET /api/me/saved — barang yang disimpan (hanya yang masih boleh dilihat). */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const p = parseQuery(req, PaginationSchema);
  const rows = await query<ReportRow & { saved_at: Date }>(
    `${REPORT_SELECT.replace("SELECT r.*,", "SELECT r.*, s2.created_at AS saved_at, count(*) OVER () AS total_count,")}
     JOIN saved_items s2 ON s2.report_id = r.id AND s2.user_id = $1
     WHERE (r.status = ANY($2) OR r.reporter_id = $1)
     ORDER BY s2.created_at DESC
     LIMIT $3 OFFSET $4`,
    [viewer.id, PUBLIC_REPORT_STATUSES, p.limit, offsetOf(p)],
  );
  return ok(paged(rows.map((r) => toReportDto(r, viewer)), p, Number(rows[0]?.total_count ?? 0)));
});
