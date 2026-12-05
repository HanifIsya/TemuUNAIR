import { requireUser } from "@/lib/auth";
import { queryOne } from "@/lib/db";
import { ok, route } from "@/lib/http";

/** GET /api/notifications/unread-count — badge lonceng di Beranda. */
export const GET = route(async (req) => {
  const user = await requireUser(req);
  const row = await queryOne<{ count: string }>(
    "SELECT count(*) FROM notifications WHERE user_id = $1 AND read_at IS NULL",
    [user.id],
  );
  return ok({ count: Number(row?.count ?? 0) });
});
