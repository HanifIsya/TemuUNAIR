/**
 * Hook domain. Dipanggil SETELAH transaksi perubahan laporan di-commit.
 * Prompt 3 akan mengisi onReportChanged dengan matching (hitung ulang tabel matches,
 * status turunan, dan notifikasi sesuai backend-design §5.1).
 */
export type ReportChangeReason = "created" | "updated" | "verified" | "rejected" | "cancelled";

export async function onReportChanged(_reportId: string, _reason: ReportChangeReason): Promise<void> {
  // Sengaja kosong sampai Prompt 3.
}
