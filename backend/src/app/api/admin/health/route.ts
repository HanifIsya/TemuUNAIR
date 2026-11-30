import { requireAdmin } from "@/lib/auth";
import { ok, route } from "@/lib/http";

/**
 * GET /api/admin/health — endpoint utilitas khusus admin untuk memverifikasi otorisasi role
 * (user → 403, tanpa token → 401). Endpoint fitur admin menyusul di Prompt 3–5.
 */
export const GET = route(async (req) => {
  const admin = await requireAdmin(req);
  return ok({ status: "ok", role: admin.role, isSuperAdmin: admin.is_super_admin });
});
