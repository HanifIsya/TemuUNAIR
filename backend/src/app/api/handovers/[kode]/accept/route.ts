import { requireUser } from "@/lib/auth";
import { addSystemMessage } from "@/lib/conversations";
import { withTransaction } from "@/lib/db";
import { assertDirectReportsAvailable } from "@/lib/direct-contact";
import { longDateLabel, wibTimeLabel } from "@/lib/format";
import { assertParty, loadHandoverForAction } from "@/lib/handover-actions";
import { expireStaleHandovers, findHandoverByKode, recomputeClaimReports, toHandoverDto } from "@/lib/handovers";
import { conflict, forbidden, ok, route } from "@/lib/http";
import { setInventoryStatusForReport } from "@/lib/inventory";
import { notify } from "@/lib/notifications";

/** POST /api/handovers/{kode}/accept — pihak yang TIDAK mengusulkan menyetujui jadwal → terjadwal. */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  await expireStaleHandovers();

  await withTransaction(async (tx) => {
    const h = await loadHandoverForAction(tx, kode, viewer);
    assertParty(viewer, h);
    if (h.status !== "menunggu_konfirmasi") throw conflict("Usulan ini tidak lagi menunggu konfirmasi.");
    if (h.proposed_by_id === viewer.id) throw forbidden("Usulan ini menunggu persetujuan pihak lain.");
    if (!h.scheduled_at || h.scheduled_at.getTime() <= Date.now()) throw conflict("Jadwal sudah lewat. Ajukan jadwal baru.");

    if (h.direct_contact) {
      await assertDirectReportsAvailable(tx, h.report_id, h.lost_report_id);
      const claim = await tx.query(
        "UPDATE claims SET status = 'disetujui' WHERE id = $1 AND status = 'kontak' RETURNING id",
        [h.claim_id],
      );
      if (!claim.rowCount) throw conflict("Percakapan ini tidak lagi memiliki usulan aktif.");
    }
    await tx.query("UPDATE handovers SET status = 'terjadwal' WHERE id = $1", [h.id]);
    if (h.conversation_id) {
      await tx.query("UPDATE conversations SET status = 'terjadwal' WHERE id = $1", [h.conversation_id]);
      await addSystemMessage(
        tx,
        h.conversation_id,
        `Jadwal disetujui: ${longDateLabel(h.scheduled_at)}, ${wibTimeLabel(h.scheduled_at)}${h.location_name ? ` di ${h.location_name}` : ""}. Pemilik menunjukkan QR, penemu/petugas memindainya.`,
      );
    }
    await setInventoryStatusForReport(tx, h.report_id, h.direct_contact ? ["tersimpan", "menunggu_pengambilan"] : ["menunggu_pengambilan"],
      "dijadwalkan_diambil", viewer.id, `Serah terima ${h.kode} dijadwalkan.`);
    await recomputeClaimReports(tx, [h.report_id, h.lost_report_id]);
    if (h.proposed_by_id) {
      await notify(
        h.proposed_by_id,
        "appointment",
        "Jadwal disetujui",
        `Serah terima ${h.report_name} dijadwalkan ${longDateLabel(h.scheduled_at)}, ${wibTimeLabel(h.scheduled_at)}.`,
        { route: "appointment", refId: h.kode },
        tx,
      );
    }
  });

  return ok(toHandoverDto((await findHandoverByKode(kode))!, viewer));
});
