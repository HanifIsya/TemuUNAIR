import { z } from "zod";
import { requireAdmin } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { locationSubtreeSql } from "@/lib/locations";
import { toMatchDtos, type MatchRow } from "@/lib/matching/dto";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";

const Query = PaginationSchema.extend({
  band: z.enum(["tinggi", "tinjau", "rendah"]).optional(),
  status: z.enum(["baru", "ditinjau", "diabaikan"]).optional(),
  minScore: z.coerce.number().int().min(0).max(100).optional(),
  scope: z.enum(["all", "mine"]).default("all"),
});

/**
 * GET /api/admin/matches — monitoring hasil matching. scope=mine: salah satu laporan berada
 * di wilayah lokasi penugasan admin (lokasi simpan untuk barang fisik, selain itu lokasi kejadian).
 */
export const GET = route(async (req) => {
  const admin = await requireAdmin(req);
  const q = parseQuery(req, Query);
  const params: unknown[] = [];
  const where: string[] = ["true"];
  const p = (v: unknown) => {
    params.push(v);
    return `$${params.length}`;
  };
  if (q.band) where.push(`m.band = ${p(q.band)}`);
  if (q.status) where.push(`m.status = ${p(q.status)}`);
  if (q.minScore != null) where.push(`m.score >= ${p(q.minScore)}`);
  if (q.scope === "mine" && !admin.is_super_admin) {
    params.push(admin.lokasi_penugasan_id);
    const subtree = locationSubtreeSql(params.length);
    where.push(`(COALESCE(li.location_id, l.location_id) IN ${subtree}
              OR COALESCE(fi.location_id, f.location_id) IN ${subtree})`);
  }
  const rows = await query<MatchRow>(
    `SELECT m.*, count(*) OVER () AS total_count
       FROM matches m
       JOIN reports l ON l.id = m.lost_report_id
       JOIN reports f ON f.id = m.found_report_id
       LEFT JOIN inventory_items li ON li.report_id = l.id
       LEFT JOIN inventory_items fi ON fi.report_id = f.id
      WHERE ${where.join(" AND ")}
      ORDER BY m.computed_at DESC, m.score DESC, m.id DESC
      LIMIT ${p(q.limit)} OFFSET ${p(offsetOf(q))}`,
    params,
  );
  return ok(paged(await toMatchDtos(rows, admin), q, Number(rows[0]?.total_count ?? 0)));
});
