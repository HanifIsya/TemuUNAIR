import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireAdmin } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { forbidden, notFound, ok, parseJson, route } from "@/lib/http";
import { findMatchById, toMatchDto } from "@/lib/matching/dto";
import { MATCHING_LOCK_KEY, loadMatchConfig, notifyPendingMatches, recomputeReportStatus } from "@/lib/matching/engine";
import { adminCanManageReport, findReportsByIds } from "@/lib/reports";
import { MATCH_STATUS } from "@/lib/status";

const PatchSchema = z.object({ status: z.enum(["baru", "ditinjau", "diabaikan"]) }).strict();

/**
 * PATCH /api/admin/matches/{id} — tandai baru/ditinjau/diabaikan. Admin harus berwenang atas salah satu
 * laporan pasangan (super admin bebas). Status laporan turunan dihitung ulang (mis. diabaikan → bukan
 * potensi_cocok lagi).
 */
export const PATCH = route<{ id: string }>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { id } = await params;
  const { status } = await parseJson(req, PatchSchema);

  await withTransaction(async (tx) => {
    await tx.query("SELECT pg_advisory_xact_lock($1)", [MATCHING_LOCK_KEY]);
    const match = await findMatchById(id, tx);
    if (!match) throw notFound("Hasil matching tidak ditemukan.");
    const reports = await findReportsByIds([match.lost_report_id, match.found_report_id], admin, tx);
    let allowed = false;
    for (const r of reports.values()) if (await adminCanManageReport(admin, r, tx)) allowed = true;
    if (!allowed) throw forbidden("Di luar lokasi penugasan Anda.");

    await tx.query("UPDATE matches SET status = $1 WHERE id = $2", [status, match.id]);
    const config = await loadMatchConfig(tx);
    await notifyPendingMatches(tx, config.minScore, [match.lost_report_id, match.found_report_id]);
    await recomputeReportStatus(tx, match.lost_report_id, config.minScore);
    await recomputeReportStatus(tx, match.found_report_id, config.minScore);

    const lost = reports.get(match.lost_report_id)!;
    const found = reports.get(match.found_report_id)!;
    await logAdminActivity(
      admin.id,
      "match.review",
      { type: "match", ref: String(match.id) },
      `Menandai kecocokan ${lost.kode} ↔ ${found.kode} sebagai ${MATCH_STATUS[status]}`,
      { from: match.status, to: status },
      tx,
    );
  });

  const fresh = (await findMatchById(id))!;
  return ok(await toMatchDto(fresh, admin));
});
