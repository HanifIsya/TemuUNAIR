import { requireUser } from "@/lib/auth";
import { queryOne } from "@/lib/db";
import { notFound, ok, route } from "@/lib/http";
import { toNotificationDto, type NotificationRow } from "@/lib/notifications";

/** POST /api/notifications/{id}/read — hanya notifikasi milik sendiri (selain itu 404). */
export const POST = route<{ id: string }>(async (req, { params }) => {
  const user = await requireUser(req);
  const { id } = await params;
  if (!/^\d{1,18}$/.test(id)) throw notFound("Notifikasi tidak ditemukan.");
  const row = await queryOne<NotificationRow>(
    `UPDATE notifications SET read_at = COALESCE(read_at, now())
      WHERE id = $1 AND user_id = $2 RETURNING *`,
    [id, user.id],
  );
  if (!row) throw notFound("Notifikasi tidak ditemukan.");
  return ok(toNotificationDto(row));
});
