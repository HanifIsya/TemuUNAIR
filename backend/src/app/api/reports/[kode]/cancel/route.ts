import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { onReportChanged } from "@/lib/hooks";
import { conflict, forbidden, notFound, ok, parseJson, route } from "@/lib/http";
import { notify } from "@/lib/notifications";
import {
  CANCELLABLE_STATUSES,
  canView,
  cancelOpenClaims,
  changeReportStatus,
  findReportByKode,
  toReportDetailDto,
} from "@/lib/reports";
import { REPORT_STATUS } from "@/lib/status";

const CancelSchema = z.object({ reason: z.string().trim().max(500).optional() }).strict();

/** POST /api/reports/{kode}/cancel — pelapor membatalkan sebelum menunggu_pertemuan. */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const { reason } = await parseJson(req, CancelSchema);

  const reportId = await withTransaction(async (tx) => {
    const r = await findReportByKode(kode, viewer, tx, true);
    if (!r || !canView(viewer, r)) throw notFound("Laporan tidak ditemukan.");
    if (r.reporter_id !== viewer.id) throw forbidden("Hanya pelapor yang dapat membatalkan laporan ini.");
    if (!CANCELLABLE_STATUSES.includes(r.status)) {
      throw conflict(`Laporan tidak dapat dibatalkan pada status ${REPORT_STATUS[r.status]}.`);
    }
    await changeReportStatus(tx, r, "dibatalkan", viewer.id, reason || null);
    const cancelled = await cancelOpenClaims(tx, r.id);
    for (const c of cancelled) {
      await notify(
        c.claimant_id,
        "claim",
        "Klaim dibatalkan",
        `Laporan ${r.name} dibatalkan oleh pelapor, sehingga klaim ${c.kode} ditutup.`,
        { route: "claim-detail", refId: c.kode },
        tx,
      );
    }
    return r.id;
  });

  await onReportChanged(reportId, "cancelled");
  const fresh = (await findReportByKode(kode, viewer))!;
  return ok(await toReportDetailDto(fresh, viewer));
});
