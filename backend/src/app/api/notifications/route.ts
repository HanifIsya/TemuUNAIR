import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { toNotificationDto, type NotificationRow } from "@/lib/notifications";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";

const ListQuery = PaginationSchema.extend({
  type: z.enum(["match", "chat", "appointment", "report", "claim", "handover", "system"]).optional(),
  unread: z.enum(["true", "false"]).optional(),
});

/** GET /api/notifications — terbaru dulu. */
export const GET = route(async (req) => {
  const user = await requireUser(req);
  const q = parseQuery(req, ListQuery);
  const params: unknown[] = [user.id];
  const where = ["user_id = $1"];
  if (q.type) {
    params.push(q.type);
    where.push(`type = $${params.length}`);
  }
  if (q.unread === "true") where.push("read_at IS NULL");
  params.push(q.limit, offsetOf(q));
  const rows = await query<NotificationRow & { total_count: string }>(
    `SELECT *, count(*) OVER () AS total_count FROM notifications
      WHERE ${where.join(" AND ")}
      ORDER BY created_at DESC, id DESC
      LIMIT $${params.length - 1} OFFSET $${params.length}`,
    params,
  );
  return ok(paged(rows.map(toNotificationDto), q, Number(rows[0]?.total_count ?? 0)));
});
