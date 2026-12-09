import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireUser } from "@/lib/auth";
import { assertCanDecide, loadClaimForAction } from "@/lib/claim-actions";
import { findClaimByKode, toClaimDto } from "@/lib/claims";
import { createConversationForClaim, getConversationForViewer, toConversationDto } from "@/lib/conversations";
import { withTransaction } from "@/lib/db";
import { recomputeClaimReports } from "@/lib/handovers";
import { conflict, ok, parseJson, route } from "@/lib/http";
import { setInventoryStatusForReport } from "@/lib/inventory";
import { notify } from "@/lib/notifications";

const ApproveSchema = z.object({ note: z.string().trim().max(500).optional() }).strict();

/**
 * POST /api/claims/{kode}/approve — verifikator menyetujui. Maksimal satu klaim disetujui per laporan;
 * klaim terbuka lain DITAHAN. Membuat percakapan transaksi (1-1 dengan klaim).
 */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const { note } = await parseJson(req, ApproveSchema);

  const conversationId = await withTransaction(async (tx) => {
    const c = await loadClaimForAction(tx, kode, viewer);
    if (c.status !== "menunggu_verifikasi") throw conflict("Klaim ini sudah diputuskan.");
    if (c.approved_other) throw conflict("Barang ini sedang dalam proses serah terima dengan pengklaim lain.");
    await assertCanDecide(tx, viewer, c);
    if (c.lost_report_id) {
      const { rowCount } = await tx.query(
        `SELECT 1 FROM claims WHERE direct_contact AND lost_report_id = $1 AND status IN ('disetujui', 'selesai')`,
        [c.lost_report_id],
      );
      if (rowCount) throw conflict("Laporan kehilangan sudah mengikuti transaksi serah terima lain.");
    }

    // Barang titipan: admin yang menyetujui menjadi pemegang barang (lawan bicara pengklaim).
    const holderId = c.found_source === "admin_titip" ? viewer.id : c.holder_id;
    await tx.query(
      `UPDATE claims SET status = 'disetujui', reviewed_by_id = $2, review_note = $3, reviewed_at = now(), holder_id = $4
        WHERE id = $1`,
      [c.id, viewer.id, note || null, holderId],
    );
    const convId = await createConversationForClaim(tx, {
      id: c.id,
      found_report_id: c.found_report_id,
      claimant_id: c.claimant_id,
      holder_id: holderId,
    });
    await setInventoryStatusForReport(tx, c.found_report_id, ["tersimpan"], "menunggu_pengambilan", viewer.id, `Klaim ${c.kode} disetujui.`);
    await recomputeClaimReports(tx, [c.found_report_id, c.lost_report_id]);

    if (viewer.role === "admin") {
      await logAdminActivity(viewer.id, "claim.approve", { type: "claim", ref: c.kode }, `Menyetujui klaim ${c.kode} (${c.found_kode})`, null, tx);
    }
    await notify(
      c.claimant_id,
      "claim",
      "Klaim disetujui",
      `Klaim ${c.kode} untuk ${c.found_kode} disetujui. Atur serah terima lewat chat.`,
      { route: "chat-room", refId: convId },
      tx,
    );
    if (viewer.id !== holderId) {
      await notify(holderId, "claim", "Klaim disetujui petugas", `Klaim ${c.kode} disetujui. Chat serah terima dibuka.`, { route: "chat-room", refId: convId }, tx);
    }
    const held = await tx.query<{ claimant_id: string; kode: string }>(
      "SELECT claimant_id, kode FROM claims WHERE found_report_id = $1 AND status = 'menunggu_verifikasi'",
      [c.found_report_id],
    );
    for (const h of held.rows) {
      await notify(
        h.claimant_id,
        "claim",
        "Klaim ditahan",
        `Klaim lain untuk ${c.found_kode} sedang diproses serah terima. Klaim ${h.kode} ditahan sampai proses itu selesai.`,
        { route: "claim-detail", refId: h.kode },
        tx,
      );
    }
    return convId;
  });

  const claim = (await findClaimByKode(kode))!;
  const conversation =
    claim.claimant_id === viewer.id || claim.holder_id === viewer.id
      ? toConversationDto(await getConversationForViewer(conversationId, viewer), viewer)
      : { id: conversationId };
  return ok({ claim: await toClaimDto(claim, viewer), conversation });
});
