import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { REPORT_SELECT, toReportDto, type ReportRow } from "@/lib/reports";
import { REPORT_STATUS, type ReportStatus } from "@/lib/status";

const MineQuery = PaginationSchema.extend({
  type: z.enum(["all", "lost", "found"]).default("all"),
  status: z.enum(Object.keys(REPORT_STATUS) as [ReportStatus, ...ReportStatus[]]).optional(),
});

/** GET /api/me/reports — Laporan Saya (termasuk status non-publik). */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const q = parseQuery(req, MineQuery);
  const params: unknown[] = [viewer.id];
  const where = ["r.reporter_id = $1"];
  if (q.type !== "all") {
    params.push(q.type);
    where.push(`r.type = $${params.length}`);
  }
  if (q.status) {
    params.push(q.status);
    where.push(`r.status = $${params.length}`);
  }
  params.push(q.limit, offsetOf(q));
  const rows = await query<ReportRow>(
    `${REPORT_SELECT.replace("SELECT r.*,", "SELECT r.*, count(*) OVER () AS total_count,")}
     WHERE ${where.join(" AND ")}
     ORDER BY r.created_at DESC, r.id DESC
     LIMIT $${params.length - 1} OFFSET $${params.length}`,
    params,
  );
  return ok(paged(rows.map((r) => toReportDto(r, viewer)), q, Number(rows[0]?.total_count ?? 0)));
});
