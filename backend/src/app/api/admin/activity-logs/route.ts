import { z } from "zod";
import { requireAdmin } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";

const Query = PaginationSchema.extend({
  adminId: z.union([z.enum(["me", "all"]), z.string().regex(/^\d{1,18}$/)]).default("me"),
  action: z.string().trim().max(60).optional(),
  from: z.iso.date().optional(),
  to: z.iso.date().optional(),
});

/** GET /api/admin/activity-logs — default log admin yang login; adminId=all untuk semua. Tanggal WIB. */
export const GET = route(async (req) => {
  const admin = await requireAdmin(req);
  const q = parseQuery(req, Query);
  const params: unknown[] = [];
  const p = (v: unknown) => {
    params.push(v);
    return `$${params.length}`;
  };
  const where = ["true"];
  if (q.adminId === "me") where.push(`l.admin_id = ${p(admin.id)}`);
  else if (q.adminId !== "all") where.push(`l.admin_id = ${p(q.adminId)}`);
  if (q.action) where.push(`l.action = ${p(q.action)}`);
  if (q.from) where.push(`(l.created_at AT TIME ZONE 'Asia/Jakarta')::date >= ${p(q.from)}::date`);
  if (q.to) where.push(`(l.created_at AT TIME ZONE 'Asia/Jakarta')::date <= ${p(q.to)}::date`);
  const rows = await query<{
    id: string;
    admin: string;
    action: string;
    description: string;
    entity_type: string | null;
    entity_ref: string | null;
    metadata: unknown;
    created_at: Date;
    total_count: string;
  }>(
    `SELECT l.*, u.name AS admin, count(*) OVER () AS total_count
       FROM admin_activity_logs l JOIN users u ON u.id = l.admin_id
      WHERE ${where.join(" AND ")}
      ORDER BY l.created_at DESC, l.id DESC
      LIMIT ${p(q.limit)} OFFSET ${p(offsetOf(q))}`,
    params,
  );
  return ok(
    paged(
      rows.map((l) => ({
        id: Number(l.id),
        admin: l.admin,
        action: l.action,
        description: l.description,
        entityType: l.entity_type,
        entityRef: l.entity_ref,
        metadata: l.metadata,
        at: l.created_at.toISOString(),
      })),
      q,
      Number(rows[0]?.total_count ?? 0),
    ),
  );
});
