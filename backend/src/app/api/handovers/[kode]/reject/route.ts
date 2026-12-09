import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { addSystemMessage } from "@/lib/conversations";
import { withTransaction } from "@/lib/db";
import { longDateLabel, wibTimeLabel } from "@/lib/format";
import { ScheduleSchema, assertParty, loadHandoverForAction, validateSchedule } from "@/lib/handover-actions";
import { expireStaleHandovers, findHandoverById, recomputeClaimReports, releaseDirectReservation, toHandoverDto } from "@/lib/handovers";
import { assertDirectReportsAvailable } from "@/lib/direct-contact";
import { conflict, ok, parseJson, route } from "@/lib/http";
import { setInventoryStatusForReport } from "@/lib/inventory";
import { notify } from "@/lib/notifications";

const RejectSchema = z
  .object({
    reason: z.string().trim().max(500).optional(),
    proposeNew: ScheduleSchema.optional(),
  })
  .strict();

/**
 * POST /api/handovers/{kode}/reject — tolak usulan / batalkan jadwal (status menunggu_konfirmasi atau terjadwal).
 * `proposeNew` → serah terima lama dibatalkan dan usulan baru dibuat atas nama penolak.
 */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const body = await parseJson(req, RejectSchema);
  await expireStaleHandovers();

  const resultId = await withTransaction(async (tx) => {
    const h = await loadHandoverForAction(tx, kode, viewer);
    assertParty(viewer, h);
    if (h.status !== "menunggu_konfirmasi" && h.status !== "terjadwal") {
      throw conflict("Serah terima ini tidak dapat ditolak pada statusnya sekarang.");
    }
    const newAt = body.proposeNew ? await validateSchedule(tx, body.proposeNew, "proposeNew.") : null;

    await tx.query("UPDATE handovers SET status = 'dibatalkan', cancel_reason = $2, qr_token_hash = NULL WHERE id = $1", [
      h.id,
      body.reason || "Ditolak salah satu pihak.",
    ]);
    if (h.status === "terjadwal") {
      await releaseDirectReservation(tx, h);
      await setInventoryStatusForReport(tx, h.report_id, ["dijadwalkan_diambil"],
        h.direct_contact ? "tersimpan" : "menunggu_pengambilan", viewer.id, `Jadwal ${h.kode} dibatalkan.`);
    }

    let resultHandoverId = h.id;
    let message = `Jadwal serah terima ${h.kode} ditolak${body.reason ? `: ${body.reason}` : "."}`;
    if (body.proposeNew && newAt) {
      if (h.direct_contact) {
        await recomputeClaimReports(tx, [h.report_id, h.lost_report_id]);
        await assertDirectReportsAvailable(tx, h.report_id, h.lost_report_id);
      }
      const { rows } = await tx.query<{ id: string; kode: string }>(
        `INSERT INTO handovers (claim_id, conversation_id, report_id, inventory_item_id, owner_id, holder_id, proposed_by_id,
                                scheduled_at, meeting_location_id, note, status, method)
         VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'menunggu_konfirmasi', 'qr') RETURNING id, kode`,
        [h.claim_id, h.conversation_id, h.report_id, h.inventory_item_id, h.owner_id, h.holder_id, viewer.id, newAt, body.proposeNew.meetingLocationId, body.proposeNew.note || null],
      );
      resultHandoverId = rows[0]!.id;
      const { rows: loc } = await tx.query<{ name: string }>("SELECT name FROM locations WHERE id = $1", [body.proposeNew.meetingLocationId]);
      message += ` Usulan baru: ${longDateLabel(newAt)}, ${wibTimeLabel(newAt)} di ${loc[0]!.name}.`;
    }
    if (h.conversation_id) {
      await tx.query("UPDATE conversations SET status = $2 WHERE id = $1 AND status NOT IN ('selesai', 'ditutup')", [
        h.conversation_id,
        body.proposeNew ? "menunggu_jadwal" : "aktif",
      ]);
      await addSystemMessage(tx, h.conversation_id, message);
    }
    await recomputeClaimReports(tx, [h.report_id, h.lost_report_id]);
    const other = viewer.id === h.owner_id ? h.holder_id : h.owner_id;
    await notify(
      other,
      "appointment",
      body.proposeNew ? "Jadwal ditolak, ada usulan baru" : "Jadwal serah terima ditolak",
      message,
      { route: "appointment", refId: h.kode },
      tx,
    );
    return resultHandoverId;
  });

  return ok(toHandoverDto((await findHandoverById(resultId))!, viewer));
});
