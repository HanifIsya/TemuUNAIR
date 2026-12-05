import { requireUser } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { loadHandoverForAction } from "@/lib/handover-actions";
import { QR_TTL_MS, expireStaleHandovers, hashToken, newQrToken } from "@/lib/handovers";
import { conflict, forbidden, ok, route } from "@/lib/http";

/**
 * GET /api/handovers/{kode}/qr — HANYA pemilik, hanya saat terjadwal. Setiap panggilan membuat token baru
 * (≥128 bit, berlaku 30 menit); hanya hash SHA-256 yang disimpan, token lama otomatis gugur.
 */
export const GET = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  await expireStaleHandovers();

  const result = await withTransaction(async (tx) => {
    const h = await loadHandoverForAction(tx, kode, viewer);
    if (viewer.id !== h.owner_id) throw forbidden("Hanya pemilik barang yang dapat menampilkan QR serah terima.");
    if (h.status !== "terjadwal") throw conflict("QR hanya tersedia untuk serah terima yang sudah terjadwal.");
    const token = newQrToken();
    const expiresAt = new Date(Date.now() + QR_TTL_MS);
    await tx.query("UPDATE handovers SET qr_token_hash = $2, qr_expires_at = $3 WHERE id = $1", [h.id, hashToken(token), expiresAt]);
    return {
      handoverId: h.kode,
      qrPayload: `temuunair:v1:${h.kode}:${token}`,
      expiresAt: expiresAt.toISOString(),
      item: { id: h.report_kode, name: h.report_name },
    };
  });
  return ok(result);
});
