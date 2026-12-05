import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { pool, query } from "@/lib/db";
import { forbidden, ok, parseQuery, route } from "@/lib/http";
import { toMatchDtos, userMatchVisibilitySql, type MatchRow } from "@/lib/matching/dto";
import { VERIFIED_ACTIVE_STATUSES, loadMatchConfig } from "@/lib/matching/engine";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { getVisibleReport } from "@/lib/reports";

const Query = PaginationSchema.extend({
  // Hanya admin: filter status match (default semua).
  status: z.enum(["baru", "ditinjau", "diabaikan"]).optional(),
});

/**
 * GET /api/reports/{kode}/matches — pelapor: match yang terlihat (lawan terverifikasi, ≥ minScore);
 * admin: semua match laporan ini.
 */
export const GET = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const q = parseQuery(req, Query);
  const report = await getVisibleReport(kode, viewer);
  const isAdmin = viewer.role === "admin";
  if (!isAdmin && report.reporter_id !== viewer.id) {
    throw forbidden("Hasil matching hanya dapat dilihat oleh pelapor dan admin.");
  }

  const { minScore } = await loadMatchConfig(pool());
  const params2: unknown[] = [report.id];
  const where = ["(m.lost_report_id = $1 OR m.found_report_id = $1)"];
  if (isAdmin) {
    if (q.status) {
      params2.push(q.status);
      where.push(`m.status = $${params2.length}`);
    }
  } else {
    params2.push(viewer.id, VERIFIED_ACTIVE_STATUSES, minScore);
    where.push(userMatchVisibilitySql("$2", "$3", "$4"));
  }
  params2.push(q.limit, offsetOf(q));
  const rows = await query<MatchRow>(
    `SELECT m.*, count(*) OVER () AS total_count
       FROM matches m JOIN reports l ON l.id = m.lost_report_id JOIN reports f ON f.id = m.found_report_id
      WHERE ${where.join(" AND ")}
      ORDER BY m.score DESC, m.id
      LIMIT $${params2.length - 1} OFFSET $${params2.length}`,
    params2,
  );
  return ok(paged(await toMatchDtos(rows, viewer), q, Number(rows[0]?.total_count ?? 0)));
});
