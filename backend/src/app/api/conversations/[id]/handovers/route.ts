import { requireUser } from "@/lib/auth";
import { addSystemMessage, getConversationForViewer, LOCKED_CLOSED, LOCKED_DONE } from "@/lib/conversations";
import { withTransaction } from "@/lib/db";
import { assertDirectReportsAvailable } from "@/lib/direct-contact";
import { longDateLabel, wibTimeLabel } from "@/lib/format";
import { ScheduleSchema, validateSchedule } from "@/lib/handover-actions";
import { expireStaleHandovers, findHandoverById, toHandoverDto } from "@/lib/handovers";
import { conflict, ok, parseJson, route } from "@/lib/http";
import { lockReports } from "@/lib/locks";
import { notify } from "@/lib/notifications";

/** POST /api/conversations/{id}/handovers — "Ajukan serah terima" (jadwal + titik temu). */
export const POST = route<{ id: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { id } = await params;
  const body = await parseJson(req, ScheduleSchema);
  await expireStaleHandovers();

  const handoverId = await withTransaction(async (tx) => {
    const conv = await getConversationForViewer(id, viewer, tx);
    const { rows: claimRows } = await tx.query<{ lost_report_id: string | null; status: string }>(
      "SELECT lost_report_id, status FROM claims WHERE id = $1",
      [conv.claim_id],
    );
    await lockReports(tx, [conv.report_id, claimRows[0]?.lost_report_id]);
    const { rows: lock } = await tx.query<{ status: string }>("SELECT status FROM conversations WHERE id = $1 FOR UPDATE", [conv.id]);
    if (lock[0]!.status === "selesai") throw conflict(LOCKED_DONE);
    if (lock[0]!.status === "ditutup") throw conflict(LOCKED_CLOSED);
    const { rows: claimNow } = await tx.query<{ status: string }>("SELECT status FROM claims WHERE id = $1 FOR UPDATE", [conv.claim_id]);
    if (claimNow[0]?.status === "kontak") {
      await assertDirectReportsAvailable(tx, conv.report_id, claimRows[0]!.lost_report_id);
    } else if (claimNow[0]?.status !== "disetujui") {
      throw conflict("Percakapan ini tidak dapat menjadwalkan serah terima.");
    }
    const { rows: active } = await tx.query(
      "SELECT 1 FROM handovers WHERE claim_id = $1 AND status IN ('menunggu_konfirmasi', 'terjadwal')",
      [conv.claim_id],
    );
    if (active.length) throw conflict("Sudah ada usulan atau jadwal serah terima yang aktif. Tolak/batalkan dulu untuk mengajukan yang baru.");

    const at = await validateSchedule(tx, body);
    const { rows: inv } = await tx.query<{ id: string }>("SELECT id FROM inventory_items WHERE report_id = $1", [conv.report_id]);
    const { rows } = await tx.query<{ id: string; kode: string }>(
      `INSERT INTO handovers (claim_id, conversation_id, report_id, inventory_item_id, owner_id, holder_id, proposed_by_id,
                              scheduled_at, meeting_location_id, note, status, method)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, 'menunggu_konfirmasi', 'qr') RETURNING id, kode`,
      [conv.claim_id, conv.id, conv.report_id, inv[0]?.id ?? null, conv.claimant_id, conv.holder_id, viewer.id, at, body.meetingLocationId, body.note || null],
    );
    const created = rows[0]!;
    await tx.query("UPDATE conversations SET status = 'menunggu_jadwal' WHERE id = $1", [conv.id]);
    const { rows: loc } = await tx.query<{ name: string }>("SELECT name FROM locations WHERE id = $1", [body.meetingLocationId]);
    await addSystemMessage(tx, conv.id, `Usulan serah terima: ${longDateLabel(at)}, ${wibTimeLabel(at)} di ${loc[0]!.name}.`);
    const other = conv.claimant_id === viewer.id ? conv.holder_id : conv.claimant_id;
    await notify(
      other,
      "appointment",
      "Usulan jadwal serah terima",
      `${viewer.name.split(" ")[0]} mengusulkan serah terima ${longDateLabel(at)}, ${wibTimeLabel(at)} di ${loc[0]!.name}.`,
      { route: "appointment", refId: created.kode },
      tx,
    );
    return created.id;
  });

  return ok(toHandoverDto((await findHandoverById(handoverId))!, viewer), 201);
});
