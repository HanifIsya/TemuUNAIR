import { adminUserDetail } from "@/lib/admin-users";
import { requireAdmin } from "@/lib/auth";
import { notFound, ok, route } from "@/lib/http";

/** GET /api/admin/users/{id} — detail + jumlah aktivitas, rating, aktivitas terbaru. */
export const GET = route<{ id: string }>(async (req, { params }) => {
  await requireAdmin(req);
  const { id } = await params;
  if (!/^\d{1,18}$/.test(id)) throw notFound("Pengguna tidak ditemukan.");
  const detail = await adminUserDetail(id);
  if (!detail) throw notFound("Pengguna tidak ditemukan.");
  return ok(detail);
});
