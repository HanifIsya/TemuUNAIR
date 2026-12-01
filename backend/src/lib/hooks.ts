import { aiConfigured, aiEmbed } from "./ai";
import { query, queryOne, withTransaction } from "./db";
import { MATCHING_LOCK_KEY, processReportChange } from "./matching/engine";
import { fileUrl } from "./uploads";

/**
 * Hook domain, dipanggil SETELAH transaksi perubahan laporan di-commit.
 * Error di sini tidak boleh menggagalkan request laporan — hanya dicatat di log.
 */
export type ReportChangeReason = "created" | "updated" | "verified" | "rejected" | "cancelled" | "claim" | "handover";

export async function onReportChanged(reportId: string, reason: ReportChangeReason): Promise<void> {
  try {
    if ((reason === "created" || reason === "updated") && aiConfigured()) {
      await refreshEmbeddings(reportId);
    }
    await runMatching(reportId);
  } catch (err) {
    console.error(`[matching] gagal memproses laporan ${reportId} (${reason}):`, err);
  }
}

/** Matching satu laporan dalam satu transaksi, diserialkan dengan advisory lock. */
export async function runMatching(reportId: string): Promise<void> {
  await withTransaction(async (tx) => {
    await tx.query("SELECT pg_advisory_xact_lock($1)", [MATCHING_LOCK_KEY]);
    await processReportChange(tx, reportId);
  });
}

/**
 * Minta embedding teks (nama + deskripsi — tidak pernah ciri khusus) dan foto ke layanan AI.
 * Dijalankan di luar transaksi (panggilan jaringan). Gagal → embedding dibiarkan apa adanya.
 */
async function refreshEmbeddings(reportId: string): Promise<void> {
  const r = await queryOne<{ name: string; description: string; image_key: string | null }>(
    `SELECT r.name, r.description, u.file_key AS image_key
       FROM reports r LEFT JOIN uploads u ON u.id = r.image_upload_id WHERE r.id = $1`,
    [reportId],
  );
  if (!r) return;
  const result = await aiEmbed({ text: `${r.name}. ${r.description}`, imageUrl: fileUrl(r.image_key) });
  if (!result) return;
  await query(
    `UPDATE reports SET text_embedding = $1, image_embedding = $2, embedding_model = $3, embedded_at = now()
      WHERE id = $4`,
    [result.textEmbedding ?? null, result.imageEmbedding ?? null, result.model, reportId],
  );
}

