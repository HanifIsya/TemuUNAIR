import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { findClaimById, refreshDisputed, toClaimDto } from "@/lib/claims";
import { withTransaction } from "@/lib/db";
import { recomputeClaimReports } from "@/lib/handovers";
import { conflict, forbidden, notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { lockReports } from "@/lib/locks";
import { notify, notifyAdminsFor } from "@/lib/notifications";
import { CLAIMABLE_STATUSES, findReportByKode, isPublicStatus, scopeLocationOf } from "@/lib/reports";

const ClaimSchema = z
  .object({
    lostReportId: z.string().regex(/^TMU-\d{1,9}$/, "Kode laporan hilang tidak valid.").nullable().optional(),
    proofText: z.string().trim().min(20, "Bukti kepemilikan minimal 20 karakter.").max(2000),
    ciriAnswer: z.string().trim().min(3, "Jawaban ciri khusus minimal 3 karakter.").max(1000),
    proofUploadIds: z.array(z.number().int().positive()).max(3, "Maksimal 3 foto bukti.").optional().default([]),
  })
  .strict();

const DUPLICATE = "Kamu sudah memiliki klaim yang sedang diproses untuk barang ini.";
const IN_HANDOVER = "Barang ini sedang dalam proses serah terima dengan pengklaim lain.";

/** POST /api/reports/{kode}/claims — "Ajukan Verifikasi Kepemilikan" untuk laporan temuan publik. */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const body = await parseJson(req, ClaimSchema);
  if (viewer.role === "admin") throw forbidden("Akun admin tidak dapat mengajukan klaim kepemilikan.");

  const claimId = await withTransaction(async (tx) => {
    const pre = await findReportByKode(kode, viewer, tx);
    if (!pre || pre.type !== "found" || !isPublicStatus(pre.status)) throw notFound("Laporan temuan tidak ditemukan.");

    let lostId: string | null = null;
    if (body.lostReportId) {
      const lost = await findReportByKode(body.lostReportId, viewer, tx);
      if (!lost || lost.reporter_id !== viewer.id || lost.type !== "lost") {
        throw unprocessable("Data yang dikirim tidak valid.", {
          issues: [{ path: "lostReportId", code: "custom", message: "Laporan hilang harus milikmu sendiri." }],
        });
      }
      if (["selesai", "ditolak", "dibatalkan"].includes(lost.status)) {
        throw conflict("Laporan hilang yang ditautkan sudah ditutup.");
      }
      lostId = lost.id;
    }

    // Kunci laporan (urut id) supaya pembuatan klaim & approve bersamaan diserialkan.
    await lockReports(tx, [pre.id, lostId]);
    const r = (await findReportByKode(kode, viewer, tx))!;
    if (r.reporter_id === viewer.id) throw forbidden("Kamu tidak dapat mengklaim laporan temuanmu sendiri.");

    const { rows: state } = await tx.query<{ approved: boolean; mine: boolean }>(
      `SELECT bool_or(status = 'disetujui') AS approved,
              bool_or(claimant_id = $2 AND status IN ('kontak', 'menunggu_verifikasi', 'disetujui')) AS mine
         FROM claims WHERE found_report_id = $1`,
      [r.id, viewer.id],
    );
    if (state[0]?.mine) throw conflict(DUPLICATE);
    if (state[0]?.approved || ["menunggu_pertemuan", "terjadwal"].includes(r.status)) throw conflict(IN_HANDOVER);
    if (!CLAIMABLE_STATUSES.includes(r.status)) throw conflict("Laporan ini sudah ditutup dan tidak dapat diklaim.");

    if (body.proofUploadIds.length) {
      const { rows } = await tx.query<{ n: string }>(
        `SELECT count(*) AS n FROM uploads WHERE id = ANY($1::bigint[]) AND owner_id = $2 AND purpose = 'claim_proof'`,
        [body.proofUploadIds, viewer.id],
      );
      if (Number(rows[0]?.n) !== new Set(body.proofUploadIds).size) {
        throw unprocessable("Data yang dikirim tidak valid.", {
          issues: [{ path: "proofUploadIds", code: "custom", message: "Foto bukti harus diunggah olehmu dengan purpose=claim_proof." }],
        });
      }
    }

    const matchRow = lostId
      ? (await tx.query<{ id: string }>("SELECT id FROM matches WHERE lost_report_id = $1 AND found_report_id = $2", [lostId, r.id])).rows[0]
      : undefined;
    const { rows } = await tx.query<{ id: string; kode: string }>(
      `INSERT INTO claims (found_report_id, lost_report_id, claimant_id, holder_id, match_id, proof_text, ciri_answer, proof_upload_ids)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id, kode`,
      [r.id, lostId, viewer.id, r.reporter_id, matchRow?.id ?? null, body.proofText, body.ciriAnswer, [...new Set(body.proofUploadIds)]],
    );
    const created = rows[0]!;
    const disputed = await refreshDisputed(tx, r.id);
    await recomputeClaimReports(tx, [r.id, lostId]);

    // Notifikasi ke verifikator.
    const link = { route: "claim-review", refId: created.kode };
    if (r.source === "admin_titip" || disputed) {
      await notifyAdminsFor(
        scopeLocationOf(r),
        "claim",
        disputed ? "Klaim ganda perlu diputuskan" : "Klaim baru untuk barang titipan",
        `${r.name} (${r.kode}) memiliki klaim ${disputed ? "lebih dari satu — sengketa" : "baru"} yang perlu diverifikasi.`,
        { route: "admin-claim", refId: created.kode },
        tx,
      );
      if (disputed && r.source === "user") {
        await notify(
          r.reporter_id,
          "claim",
          "Klaim ganda untuk barang temuanmu",
          `${r.name} diklaim lebih dari satu orang. Keputusan diambil petugas Lost & Found.`,
          { route: "item", refId: r.kode },
          tx,
        );
      }
    } else {
      await notify(
        r.reporter_id,
        "claim",
        "Klaim kepemilikan baru",
        `Seseorang mengajukan verifikasi kepemilikan untuk ${r.name}. Periksa jawaban ciri khususnya.`,
        link,
        tx,
      );
    }
    return created.id;
  });

  const claim = (await findClaimById(claimId))!;
  return ok(await toClaimDto(claim, viewer), 201);
});
