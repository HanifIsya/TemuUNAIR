import { logAdminActivity } from "@/lib/activity";
import { requireAdmin } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { onReportChanged } from "@/lib/hooks";
import { conflict, forbidden, notFound, ok, route } from "@/lib/http";
import { notify } from "@/lib/notifications";
import {
  adminCanManageReport,
  changeReportStatus,
  findReportByKode,
  toReportDetailDto,
  verifiedStatusFor,
} from "@/lib/reports";
import { REPORT_STATUS } from "@/lib/status";

const OUT_OF_SCOPE = "Di luar lokasi penugasan Anda.";

/** POST /api/admin/reports/{kode}/verify — menunggu_verifikasi → aktif (lost) / menunggu_klaim (found). */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { kode } = await params;

  const reportId = await withTransaction(async (tx) => {
    const r = await findReportByKode(kode, admin, tx, true);
    if (!r) throw notFound("Laporan tidak ditemukan.");
    if (!(await adminCanManageReport(admin, r, tx))) throw forbidden(OUT_OF_SCOPE);
    if (r.status !== "menunggu_verifikasi") {
      throw conflict(`Laporan berstatus ${REPORT_STATUS[r.status]}, bukan Menunggu Verifikasi.`);
    }
    const to = verifiedStatusFor(r.type);
    await changeReportStatus(tx, r, to, admin.id, null, { verified_at: new Date(), verified_by_id: admin.id });
    await logAdminActivity(admin.id, "report.verify", { type: "report", ref: r.kode }, `Memverifikasi laporan #${r.kode}`, null, tx);
    await notify(
      r.reporter_id,
      "report",
      "Laporan terverifikasi",
      `${r.name} sudah diverifikasi petugas dan kini tampil di pencarian.`,
      { route: "item", refId: r.kode },
      tx,
    );
    return r.id;
  });

  await onReportChanged(reportId, "verified");
  const fresh = (await findReportByKode(kode, admin))!;
  return ok(await toReportDetailDto(fresh, admin));
});
