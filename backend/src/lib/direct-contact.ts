import { query, type Queryable } from "./db";
import { conflict } from "./http";
import { CLAIMABLE_STATUSES } from "./reports";
import type { ReportStatus } from "./status";

export function canContactReport(type: "lost" | "found", status: ReportStatus): boolean {
  return type === "found"
    ? CLAIMABLE_STATUSES.includes(status)
    : status === "aktif" || status === "potensi_cocok" || status === "proses_verifikasi";
}

/** Call while holding the found and linked lost report locks. */
export async function assertDirectReportsAvailable(
  tx: Queryable,
  foundId: string,
  lostId: string | null,
): Promise<void> {
  const reports = await query<{ type: "lost" | "found"; status: ReportStatus }>(
    "SELECT type, status FROM reports WHERE id = ANY($1::bigint[])",
    [lostId ? [foundId, lostId] : [foundId]],
    tx,
  );
  if (reports.length !== (lostId ? 2 : 1) || reports.some((r) => !canContactReport(r.type, r.status))) {
    throw conflict("Barang tidak lagi tersedia untuk serah terima ini.");
  }
}
