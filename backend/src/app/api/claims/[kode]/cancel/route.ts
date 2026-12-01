import { requireUser } from "@/lib/auth";
import { loadClaimForAction } from "@/lib/claim-actions";
import { findClaimByKode, refreshDisputed, toClaimDto, verifierOf } from "@/lib/claims";
import { addSystemMessage, LOCKED_CLOSED } from "@/lib/conversations";
import { withTransaction } from "@/lib/db";
import { recomputeClaimReports } from "@/lib/handovers";
import { conflict, forbidden, ok, route } from "@/lib/http";
import { setInventoryStatusForReport } from "@/lib/inventory";
import { notify, notifyAdminsFor } from "@/lib/notifications";

/**
 * POST /api/claims/{kode}/cancel — pengklaim membatalkan.
 * Bila klaim sudah disetujui: percakapan → ditutup (read-only), serah terima aktif → dibatalkan,
 * inventory kembali tersimpan, klaim yang ditahan kembali ke antrian verifikator.
 */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;

  await withTransaction(async (tx) => {
    const c = await loadClaimForAction(tx, kode, viewer);
    if (c.claimant_id !== viewer.id) throw forbidden("Hanya pengklaim yang dapat membatalkan klaim ini.");
    if (c.status !== "menunggu_verifikasi" && c.status !== "disetujui") {
      throw conflict("Klaim ini sudah selesai atau ditutup sehingga tidak dapat dibatalkan.");
    }
    const wasApproved = c.status === "disetujui";
    await tx.query("UPDATE claims SET status = 'dibatalkan' WHERE id = $1", [c.id]);

    if (wasApproved) {
      await tx.query(
        `UPDATE handovers SET status = 'dibatalkan', cancel_reason = 'Klaim dibatalkan pengklaim.', qr_token_hash = NULL
          WHERE claim_id = $1 AND status IN ('menunggu_konfirmasi', 'terjadwal')`,
        [c.id],
      );
      if (c.conversation_id) {
        await tx.query("UPDATE conversations SET status = 'ditutup', locked_at = now() WHERE id = $1", [c.conversation_id]);
        await addSystemMessage(tx, c.conversation_id, `Klaim ${c.kode} dibatalkan oleh pengklaim. ${LOCKED_CLOSED}`);
      }
      await setInventoryStatusForReport(
        tx,
        c.found_report_id,
        ["menunggu_pengambilan", "dijadwalkan_diambil"],
        "tersimpan",
        viewer.id,
        `Klaim ${c.kode} dibatalkan.`,
      );
      await notify(c.holder_id, "claim", "Klaim dibatalkan", `Pengklaim membatalkan klaim ${c.kode}. Chat serah terima ditutup.`, { route: "item", refId: c.found_kode }, tx);
    }

    const disputed = await refreshDisputed(tx, c.found_report_id);
    await recomputeClaimReports(tx, [c.found_report_id, c.lost_report_id]);

    // Klaim yang ditahan kembali ke antrian verifikator.
    const queued = await tx.query<{ claimant_id: string; kode: string }>(
      "SELECT claimant_id, kode FROM claims WHERE found_report_id = $1 AND status = 'menunggu_verifikasi'",
      [c.found_report_id],
    );
    if (wasApproved && queued.rows.length) {
      for (const q of queued.rows) {
        await notify(q.claimant_id, "claim", "Klaim kembali diproses", `Klaim ${q.kode} kembali masuk antrian verifikasi.`, { route: "claim-detail", refId: q.kode }, tx);
      }
      if (verifierOf({ found_source: c.found_source, disputed }) === "admin") {
        await notifyAdminsFor(c.scope_location_id, "claim", "Klaim menunggu keputusan", `${c.found_kode} punya klaim yang kembali menunggu verifikasi.`, { route: "admin-claim", refId: queued.rows[0]!.kode }, tx);
      } else {
        await notify(c.found_reporter_id, "claim", "Klaim menunggu keputusanmu", `${c.found_kode} punya klaim yang kembali menunggu verifikasi.`, { route: "claim-review", refId: queued.rows[0]!.kode }, tx);
      }
    }
  });

  return ok(await toClaimDto((await findClaimByKode(kode))!, viewer));
});
