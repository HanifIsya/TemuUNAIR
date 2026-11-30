import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { noContent, route } from "@/lib/http";

/**
 * POST /api/auth/logout — menaikkan token_version sehingga SEMUA token akun ini
 * (di semua perangkat) langsung ditolak dengan 401.
 */
export const POST = route(async (req) => {
  const user = await requireUser(req);
  await query("UPDATE users SET token_version = token_version + 1 WHERE id = $1", [user.id]);
  return noContent();
});
