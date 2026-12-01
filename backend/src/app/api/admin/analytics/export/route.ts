import { requireAdmin } from "@/lib/auth";
import { errorResponse, route } from "@/lib/http";

/** GET /api/admin/analytics/export — fase akhir (PDF/Excel). Sampai diimplementasikan: 501. */
export const GET = route(async (req) => {
  await requireAdmin(req);
  return errorResponse(501, "Ekspor belum tersedia.");
});
