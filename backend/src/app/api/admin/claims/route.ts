import { z } from "zod";
import { requireAdmin } from "@/lib/auth";
import { listClaimRows, toClaimDtos } from "@/lib/claims";
import { ok, parseQuery, route } from "@/lib/http";
import { locationSubtreeSql } from "@/lib/locations";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { CLAIM_STATUS, type ClaimStatus } from "@/lib/status";

const Query = PaginationSchema.extend({
  status: z.enum(Object.keys(CLAIM_STATUS) as [ClaimStatus, ...ClaimStatus[]]).optional(),
  disputed: z.enum(["true", "false"]).optional(),
  reportId: z.string().regex(/^TMU-\d{1,9}$/).optional(),
  scope: z.enum(["mine", "all"]).default("mine"),
  verifier: z.enum(["penemu", "admin"]).optional(),
});

/**
 * GET /api/admin/claims — antrian klaim. scope=mine (default): barang di wilayah lokasi penugasan
 * (lokasi simpan untuk barang fisik, selain itu lokasi kejadian). verifier=admin: barang titipan atau sengketa.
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
  if (q.status) where.push(`cl.status = ${p(q.status)}`);
  if (q.disputed) where.push(`cl.disputed = ${p(q.disputed === "true")}`);
  if (q.reportId) where.push(`f.kode = ${p(q.reportId)}`);
  if (q.verifier === "admin") where.push(`(f.source = 'admin_titip' OR cl.disputed)`);
  if (q.verifier === "penemu") where.push(`(f.source = 'user' AND NOT cl.disputed)`);
  if (q.scope === "mine" && !admin.is_super_admin) {
    params.push(admin.lokasi_penugasan_id);
    where.push(`COALESCE(inv.location_id, f.location_id) IN ${locationSubtreeSql(params.length)}`);
  }
  const filterParams = [...params];
  const rows = await listClaimRows(
    where.join(" AND "),
    params,
    `ORDER BY cl.created_at DESC, cl.id DESC LIMIT ${p(q.limit)} OFFSET ${p(offsetOf(q))}`,
  );
  const total = await listClaimRows(where.join(" AND "), filterParams, "");
  return ok(paged(await toClaimDtos(rows, admin), q, total.length));
});
