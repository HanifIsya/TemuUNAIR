import { query } from "@/lib/db";
import { ok, route } from "@/lib/http";

/** GET /api/health — cek server & koneksi DB (dipakai skrip uji untuk menunggu server siap). */
export const GET = route(async () => {
  await query("SELECT 1");
  return ok({ status: "ok", time: new Date().toISOString() });
});
