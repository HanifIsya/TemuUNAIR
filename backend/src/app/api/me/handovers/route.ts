import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { expireStaleHandovers, listHandoverRows, toHandoverDto } from "@/lib/handovers";
import { ok, parseQuery, route } from "@/lib/http";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { HANDOVER_STATUS, type HandoverStatus } from "@/lib/status";

const Query = PaginationSchema.extend({
  status: z.enum(Object.keys(HANDOVER_STATUS) as [HandoverStatus, ...HandoverStatus[]]).optional(),
});

/** GET /api/me/handovers — serah terima di mana saya pemilik atau pemegang barang. */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const q = parseQuery(req, Query);
  await expireStaleHandovers();
  const params: unknown[] = [viewer.id];
  let where = "(h.owner_id = $1 OR h.holder_id = $1)";
  if (q.status) {
    params.push(q.status);
    where += ` AND h.status = $${params.length}`;
  }
  const all = await listHandoverRows(where, params, "ORDER BY COALESCE(h.completed_at, h.scheduled_at, h.created_at) DESC, h.id DESC");
  const page = all.slice(offsetOf(q), offsetOf(q) + q.limit);
  return ok(paged(page.map((h) => toHandoverDto(h, viewer)), q, all.length));
});
