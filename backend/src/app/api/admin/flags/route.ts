import { z } from "zod";
import { inScopeSql } from "@/lib/admin-scope";
import { requireAdmin } from "@/lib/auth";
import { listFlagRows, toFlagDtos } from "@/lib/flags";
import { ok, parseQuery, route } from "@/lib/http";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";

const Query = PaginationSchema.extend({
  status: z.enum(["baru", "ditinjau", "ditolak"]).optional(),
  scope: z.enum(["all", "mine"]).default("all"),
});

/** GET /api/admin/flags — laporan informasi mencurigakan dari pengguna. */
export const GET = route(async (req) => {
  const admin = await requireAdmin(req);
  const q = parseQuery(req, Query);
  const params: unknown[] = [];
  const where = ["true"];
  if (q.status) {
    params.push(q.status);
    where.push(`f.status = $${params.length}`);
  }
  if (q.scope === "mine") where.push(inScopeSql(admin, "COALESCE(inv.location_id, r.location_id)", params));
  const rows = await listFlagRows(admin, where, params, `ORDER BY f.created_at DESC, f.id DESC LIMIT ${q.limit} OFFSET ${offsetOf(q)}`);
  return ok(paged(await toFlagDtos(rows, admin), q, Number(rows[0]?.total_count ?? 0)));
});
