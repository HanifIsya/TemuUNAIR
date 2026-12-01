import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireUser } from "@/lib/auth";
import { assertCanDecide, loadClaimForAction } from "@/lib/claim-actions";
import { findClaimByKode, refreshDisputed, toClaimDto } from "@/lib/claims";
import { withTransaction } from "@/lib/db";
import { recomputeClaimReports } from "@/lib/handovers";
import { conflict, ok, parseJson, route } from "@/lib/http";
import { notify } from "@/lib/notifications";

const RejectSchema = z
  .object({ note: z.string().trim().min(5, "Catatan penolakan minimal 5 karakter.").max(500) })
  .strict();

/** POST /api/claims/{kode}/reject — verifikator menolak (catatan wajib). Klaim yang ditahan juga boleh ditolak. */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const { note } = await parseJson(req, RejectSchema);

  await withTransaction(async (tx) => {
    const c = await loadClaimForAction(tx, kode, viewer);
    if (c.status !== "menunggu_verifikasi") throw conflict("Klaim ini sudah diputuskan.");
    await assertCanDecide(tx, viewer, c);

    await tx.query(
      `UPDATE claims SET status = 'ditolak', reviewed_by_id = $2, review_note = $3, reviewed_at = now() WHERE id = $1`,
      [c.id, viewer.id, note],
    );
    // Sisa klaim terbuka ≤ 1 → bukan sengketa lagi, verifikator kembali ke penemu (kecuali barang titipan).
    await refreshDisputed(tx, c.found_report_id);
    await recomputeClaimReports(tx, [c.found_report_id, c.lost_report_id]);
    if (viewer.role === "admin") {
      await logAdminActivity(viewer.id, "claim.reject", { type: "claim", ref: c.kode }, `Menolak klaim ${c.kode} (${c.found_kode})`, { note }, tx);
    }
    await notify(c.claimant_id, "claim", "Klaim ditolak", `Klaim ${c.kode} untuk ${c.found_kode} ditolak: ${note}`, { route: "claim-detail", refId: c.kode }, tx);
  });

  return ok(await toClaimDto((await findClaimByKode(kode))!, viewer));
});
