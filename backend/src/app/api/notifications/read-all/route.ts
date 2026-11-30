import { requireUser } from "@/lib/auth";
import { pool } from "@/lib/db";
import { ok, route } from "@/lib/http";

/** POST /api/notifications/read-all — tandai semua dibaca. */
export const POST = route(async (req) => {
  const user = await requireUser(req);
  const res = await pool().query("UPDATE notifications SET read_at = now() WHERE user_id = $1 AND read_at IS NULL", [
    user.id,
  ]);
  return ok({ updated: res.rowCount ?? 0 });
});
