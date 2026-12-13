import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { refreshDisputed } from "@/lib/claims";
import { createConversationForClaim, getConversationForViewer, toConversationDto } from "@/lib/conversations";
import { queryOne, withTransaction } from "@/lib/db";
import { assertDirectReportsAvailable } from "@/lib/direct-contact";
import { expireStaleHandovers, recomputeClaimReports } from "@/lib/handovers";
import { conflict, forbidden, notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { lockReports } from "@/lib/locks";
import { notify } from "@/lib/notifications";
import { findReportByKode, isPublicStatus, REPORT_KODE_RE } from "@/lib/reports";

const ContactSchema = z.object({ relatedReportId: z.string().regex(REPORT_KODE_RE).optional() }).strict();

/** Hubungi pelapor tanpa verifikasi kepemilikan atau reservasi barang. */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const body = await parseJson(req, ContactSchema);
  await expireStaleHandovers();
  const result = await withTransaction(async (tx) => {
    const target = await findReportByKode(kode, viewer, tx);
    if (!target || !isPublicStatus(target.status)) throw notFound("Laporan tidak ditemukan.");
    if (target.reporter_id === viewer.id) throw forbidden("Kamu tidak dapat menghubungi laporan sendiri.");
    const related = body.relatedReportId ? await findReportByKode(body.relatedReportId, viewer, tx) : null;
    if (
      (body.relatedReportId && (!related || related.reporter_id !== viewer.id || related.type === target.type)) ||
      (target.type === "lost" && !related)
    ) {
      throw unprocessable("Pilih laporan milikmu dengan jenis yang berlawanan.");
    }
    const found = target.type === "found" ? target : related!;
    const lost = target.type === "lost" ? target : related;
    const claimantId = lost?.reporter_id ?? viewer.id;
    const holderId = found.reporter_id;
    if (viewer.role === "admin" && viewer.id !== holderId) throw forbidden("Admin hanya dapat menghubungi sebagai penemu.");
    const other = viewer.id === holderId ? claimantId : holderId;
    await lockReports(tx, [found.id, lost?.id]);
    const active = await queryOne(
      "SELECT 1 FROM users WHERE id = $1 AND status = 'aktif'",
      [other],
      tx,
    );
    if (!active) throw forbidden("Akun pelapor tidak aktif.");
    const existing = await queryOne<{ id: string; lost_report_id: string | null }>(
      `SELECT cv.id, cl.lost_report_id FROM claims cl JOIN conversations cv ON cv.claim_id = cl.id
        WHERE cl.found_report_id = $1 AND cl.claimant_id = $2 AND cl.holder_id = $3
          AND cl.status IN ('kontak', 'disetujui')`,
      [found.id, claimantId, holderId],
      tx,
    );
    if (existing) {
      if (lost && existing.lost_report_id && existing.lost_report_id !== lost.id) {
        throw conflict("Percakapan ini sudah ditautkan ke laporan kehilangan lain.");
      }
      if (lost && !existing.lost_report_id) {
        // An unlinked chat may predate the owner's report. Only its owner
        // can opt in, and never change the pair after reservation.
        if (viewer.id !== claimantId) throw conflict("Minta pemilik menautkan laporan kehilangan dari akunnya.");
        await assertDirectReportsAvailable(tx, found.id, lost.id);
        const linked = await queryOne(
          `UPDATE claims SET lost_report_id = $2
            WHERE id = (SELECT claim_id FROM conversations WHERE id = $1)
              AND direct_contact AND status = 'kontak' AND lost_report_id IS NULL
            RETURNING id`,
          [existing.id, lost.id], tx,
        );
        if (!linked) throw conflict("Laporan tidak dapat ditautkan pada tahap ini.");
      }
      return { id: existing.id, created: false };
    }
    await assertDirectReportsAvailable(tx, found.id, lost?.id ?? null);

    // Percakapan baru oleh peserta yang sudah punya klaim lama melanjutkan klaimnya,
    // sehingga tidak ada dua transaksi aktif untuk pemilik dan barang yang sama.
    const legacy = await queryOne<{ id: string; lost_report_id: string | null }>(
      `SELECT id, lost_report_id FROM claims
        WHERE found_report_id = $1 AND claimant_id = $2 AND status = 'menunggu_verifikasi'`,
      [found.id, claimantId],
      tx,
    );
    if (legacy?.lost_report_id && legacy.lost_report_id !== lost?.id) {
      throw unprocessable("Pilih laporan hilang yang ditautkan ke klaim lama untuk melanjutkan.");
    }
    const claim = legacy
      ? (await queryOne<{ id: string }>(
          `UPDATE claims SET direct_contact = true, status = 'kontak', disputed = false,
                             lost_report_id = COALESCE(lost_report_id, $2)
            WHERE id = $1 RETURNING id`, [legacy.id, lost?.id ?? null], tx,
        ))!
      : (await queryOne<{ id: string }>(
          `INSERT INTO claims (found_report_id, lost_report_id, claimant_id, holder_id,
                               proof_text, ciri_answer, status, direct_contact)
           VALUES ($1, $2, $3, $4, '', '', 'kontak', true) RETURNING id`,
          [found.id, lost?.id ?? null, claimantId, holderId], tx,
        ))!;
    if (legacy) {
      await refreshDisputed(tx, found.id);
      await recomputeClaimReports(tx, [found.id, lost?.id]);
    }
    const id = await createConversationForClaim(tx, {
      id: claim.id, found_report_id: found.id, claimant_id: claimantId, holder_id: holderId,
    }, "Percakapan dibuka untuk membahas barang dan mengatur serah terima.");
    await notify(other, "chat", "Percakapan baru", `${viewer.name} menghubungimu tentang ${found.name}.`,
      { route: "chat-room", refId: id }, tx);
    return { id, created: true };
  });
  const conversation = await getConversationForViewer(result.id, viewer);
  return ok(toConversationDto(conversation, viewer), result.created ? 201 : 200);
});
