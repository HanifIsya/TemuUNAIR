import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { queryOne, withTransaction } from "@/lib/db";
import {
  HANDOVER_KODE_RE,
  QR_PAYLOAD_RE,
  completeHandover,
  expireStaleHandovers,
  findHandoverByKode,
  hashToken,
  toHandoverDto,
} from "@/lib/handovers";
import { onReportChanged } from "@/lib/hooks";
import { forbidden, ok, parseJson, route, unprocessable } from "@/lib/http";
import { lockReports } from "@/lib/locks";
import { adminCanManageReport, findReportsByIds } from "@/lib/reports";

const ScanSchema = z
  .object({
    qrPayload: z.string().trim().min(1).max(300),
    // Opsional: transaksi yang sedang dibuka pemindai; bila beda dengan isi QR → wrong_transaction.
    handoverId: z.string().regex(HANDOVER_KODE_RE).optional(),
  })
  .strict();

type Reason = "invalid" | "expired" | "used" | "wrong_transaction";
const qrError = (reason: Reason) => unprocessable("QR tidak valid", { reason });

/**
 * POST /api/handovers/scan — dipindai PENEMU (holder) atau ADMIN wilayah barang.
 * Satu transaksi: kunci laporan → kunci baris serah terima → validasi → selesaikan. Dua pindai bersamaan
 * diserialkan; yang kedua mendapat 422 reason "used".
 */
export const POST = route(async (req) => {
  const viewer = await requireUser(req);
  const body = await parseJson(req, ScanSchema);
  await expireStaleHandovers();

  const match = QR_PAYLOAD_RE.exec(body.qrPayload);
  if (!match) throw qrError("invalid");
  const [, kode, token] = match as unknown as [string, string, string];

  const pre = await findHandoverByKode(kode);
  if (!pre) throw qrError("invalid");

  // Otorisasi dulu: pihak yang tidak berhak tidak boleh mengetahui apakah QR valid.
  let allowed = viewer.id === pre.holder_id;
  if (!allowed && viewer.role === "admin" && viewer.id !== pre.owner_id) {
    const reports = await findReportsByIds([pre.report_id], viewer);
    const r = reports.get(pre.report_id);
    allowed = !!r && (await adminCanManageReport(viewer, r));
  }
  if (!allowed) throw forbidden("Hanya penemu atau petugas Lost & Found di wilayah ini yang dapat memindai QR serah terima.");
  if (body.handoverId && body.handoverId !== kode) throw qrError("wrong_transaction");

  const { handoverKode, reportIds } = await withTransaction(async (tx) => {
    await lockReports(tx, [pre.report_id, pre.lost_report_id]);
    const h = (await findHandoverByKode(kode, tx, true))!;
    const hash = hashToken(token);
    if (h.qr_token_hash !== hash) {
      const other = await queryOne("SELECT 1 FROM handovers WHERE qr_token_hash = $1 AND id <> $2", [hash, h.id], tx);
      throw qrError(other ? "wrong_transaction" : "invalid");
    }
    if (h.status === "selesai") throw qrError("used");
    if (h.status === "kedaluwarsa") throw qrError("expired");
    if (h.status !== "terjadwal") throw qrError("invalid");
    if (!h.qr_expires_at || h.qr_expires_at.getTime() < Date.now()) throw qrError("expired");

    const ids = await completeHandover(tx, h, viewer.id, "qr");
    return { handoverKode: h.kode, reportIds: ids };
  });

  // Setelah commit: laporan selesai → match-nya diabaikan & status laporan lawan dihitung ulang.
  for (const id of reportIds) await onReportChanged(id, "handover");

  const fresh = (await findHandoverByKode(handoverKode))!;
  return ok({ handover: toHandoverDto(fresh, viewer), conversationLocked: fresh.conversation_id != null });
});
