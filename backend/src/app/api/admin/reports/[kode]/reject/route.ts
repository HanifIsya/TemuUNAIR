import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireAdmin } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { onReportChanged } from "@/lib/hooks";
import { conflict, forbidden, notFound, ok, parseJson, route } from "@/lib/http";
import { notify } from "@/lib/notifications";
import {
  REJECTABLE_STATUSES,
  adminCanManageReport,
  cancelOpenClaims,
  changeReportStatus,
  findReportByKode,
  toReportDetailDto,
} from "@/lib/reports";
import { REPORT_STATUS } from "@/lib/status";

const RejectSchema = z
  .object({ reason: z.string().trim().min(5, "Alasan penolakan minimal 5 karakter.").max(500) })
  .strict();

/** POST /api/admin/reports/{kode}/reject — wajib alasan; klaim terbuka ikut ditutup. */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { kode } = await params;
  const { reason } = await parseJson(req, RejectSchema);

  const reportId = await withTransaction(async (tx) => {
    const r = await findReportByKode(kode, admin, tx, true);
    if (!r) throw notFound("Laporan tidak ditemukan.");
    if (!(await adminCanManageReport(admin, r, tx))) throw forbidden("Di luar lokasi penugasan Anda.");
    if (!REJECTABLE_STATUSES.includes(r.status)) {
      throw conflict(`Laporan berstatus ${REPORT_STATUS[r.status]} tidak dapat ditolak.`);
    }
    await changeReportStatus(tx, r, "ditolak", admin.id, reason, { reject_reason: reason });
    const cancelled = await cancelOpenClaims(tx, r.id);
    for (const c of cancelled) {
      await notify(
        c.claimant_id,
        "claim",
        "Klaim ditutup",
        `Laporan ${r.name} ditolak petugas, sehingga klaim ${c.kode} ditutup.`,
        { route: "claim-detail", refId: c.kode },
        tx,
      );
    }
    await logAdminActivity(
      admin.id,
      "report.reject",
      { type: "report", ref: r.kode },
      `Menolak laporan #${r.kode}`,
      { reason },
      tx,
    );
    await notify(r.reporter_id, "report", "Laporan ditolak", `${r.name} ditolak petugas: ${reason}`, { route: "item", refId: r.kode }, tx);
    return r.id;
  });

  await onReportChanged(reportId, "rejected");
  const fresh = (await findReportByKode(kode, admin))!;
  return ok(await toReportDetailDto(fresh, admin));
});
