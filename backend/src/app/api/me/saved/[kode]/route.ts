import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { notFound, ok, route } from "@/lib/http";
import { REPORT_KODE_RE, getVisibleReport } from "@/lib/reports";

type Params = { kode: string };

/** PUT /api/me/saved/{kode} — simpan (idempoten). */
export const PUT = route<Params>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const report = await getVisibleReport(kode, viewer);
  await query("INSERT INTO saved_items (user_id, report_id) VALUES ($1, $2) ON CONFLICT DO NOTHING", [
    viewer.id,
    report.id,
  ]);
  return ok({ saved: true });
});

/** DELETE /api/me/saved/{kode} — hapus dari simpanan (idempoten). */
export const DELETE = route<Params>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  if (!REPORT_KODE_RE.test(kode)) throw notFound("Laporan tidak ditemukan.");
  await query(
    "DELETE FROM saved_items WHERE user_id = $1 AND report_id = (SELECT id FROM reports WHERE kode = $2)",
    [viewer.id, kode],
  );
  return ok({ saved: false });
});
