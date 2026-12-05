import { requireUser } from "@/lib/auth";
import { queryOne } from "@/lib/db";
import { ok, route } from "@/lib/http";

/** GET /api/me/summary — angka untuk Laporan Saya & Profil. */
export const GET = route(async (req) => {
  const user = await requireUser(req);
  const row = await queryOne<Record<string, string>>(
    `SELECT
       (SELECT count(*) FROM reports WHERE reporter_id = $1) AS total_reports,
       (SELECT count(*) FROM reports WHERE reporter_id = $1 AND type = 'lost') AS lost_reports,
       (SELECT count(*) FROM reports WHERE reporter_id = $1 AND type = 'found') AS found_reports,
       (SELECT count(*) FROM reports WHERE reporter_id = $1
          AND status IN ('potensi_cocok', 'proses_verifikasi', 'menunggu_pertemuan', 'terjadwal')) AS matched,
       (SELECT count(*) FROM reports WHERE reporter_id = $1 AND status = 'selesai') AS completed,
       (SELECT count(*) FROM saved_items WHERE user_id = $1) AS saved_items,
       (SELECT count(*) FROM claims WHERE claimant_id = $1
          AND status IN ('menunggu_verifikasi', 'disetujui')) AS open_claims,
       (SELECT count(*) FROM claims WHERE holder_id = $1
          AND status = 'menunggu_verifikasi' AND NOT disputed) AS claims_to_review,
       (SELECT count(*) FROM conversations WHERE (claimant_id = $1 OR holder_id = $1)
          AND status NOT IN ('selesai', 'ditutup')) AS active_conversations`,
    [user.id],
  );
  const n = (k: string) => Number(row?.[k] ?? 0);
  return ok({
    totalReports: n("total_reports"),
    lostReports: n("lost_reports"),
    foundReports: n("found_reports"),
    matched: n("matched"),
    completed: n("completed"),
    savedItems: n("saved_items"),
    openClaims: n("open_claims"),
    claimsToReview: n("claims_to_review"),
    activeConversations: n("active_conversations"),
  });
});
