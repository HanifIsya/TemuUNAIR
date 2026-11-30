import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { forbidden, ok, route } from "@/lib/http";
import { getVisibleReport } from "@/lib/reports";
import { REPORT_STATUS, labelOf } from "@/lib/status";

/** GET /api/reports/{kode}/history — riwayat status (pelapor & admin). */
export const GET = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const report = await getVisibleReport(kode, viewer);
  if (report.reporter_id !== viewer.id && viewer.role !== "admin") {
    throw forbidden("Riwayat hanya dapat dilihat oleh pelapor dan admin.");
  }
  const rows = await query<{
    from_status: string | null;
    to_status: string;
    by_name: string | null;
    reason: string | null;
    created_at: Date;
  }>(
    `SELECT h.from_status, h.to_status, u.name AS by_name, h.reason, h.created_at
       FROM report_status_history h LEFT JOIN users u ON u.id = h.changed_by_id
      WHERE h.report_id = $1
      ORDER BY h.created_at, h.id`,
    [report.id],
  );
  return ok(
    rows.map((h) => ({
      from: h.from_status,
      fromLabel: labelOf(REPORT_STATUS, h.from_status),
      to: h.to_status,
      toLabel: labelOf(REPORT_STATUS, h.to_status),
      by: h.by_name ?? "Sistem",
      reason: h.reason,
      at: h.created_at.toISOString(),
    })),
  );
});
