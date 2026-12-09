import { createHash, randomBytes } from "node:crypto";
import { addSystemMessage, LOCKED_DONE } from "./conversations";
import { query, queryOne, withTransaction, type Queryable } from "./db";
import { longDateLabel, wibTimeLabel } from "./format";
import { setInventoryStatusForReport } from "./inventory";
import { lockReports } from "./locks";
import { loadMatchConfig, recomputeReportStatus } from "./matching/engine";
import { notify } from "./notifications";
import { HANDOVER_STATUS, labelOf, type HandoverStatus } from "./status";
import { fileUrl } from "./uploads";
import type { UserRow } from "./users";

export const HANDOVER_KODE_RE = /^TRX-UNAIR-\d{1,12}$/;
export const QR_TTL_MS = 30 * 60 * 1000;
export const QR_PAYLOAD_RE = /^temuunair:v1:(TRX-UNAIR-\d{1,12}):([A-Za-z0-9_-]{20,128})$/;
/** Serah terima `terjadwal` dianggap kedaluwarsa bila lewat jadwal + 24 jam tanpa pindai. */
export const SCHEDULE_GRACE_MS = 24 * 60 * 60 * 1000;

export interface HandoverRow {
  id: string;
  kode: string;
  claim_id: string;
  conversation_id: string | null;
  report_id: string;
  inventory_item_id: string | null;
  owner_id: string;
  holder_id: string;
  proposed_by_id: string | null;
  scheduled_at: Date | null;
  meeting_location_id: string | null;
  note: string | null;
  status: HandoverStatus;
  method: "qr" | "admin_manual";
  qr_token_hash: string | null;
  qr_expires_at: Date | null;
  verified_by_id: string | null;
  completed_at: Date | null;
  rating: number | null;
  rating_comment: string | null;
  cancel_reason: string | null;
  created_at: Date;
  // join
  claim_kode: string;
  lost_report_id: string | null;
  direct_contact: boolean;
  report_kode: string;
  report_name: string;
  image_key: string | null;
  inventory_kode: string | null;
  location_name: string | null;
}

const HANDOVER_SELECT = `
  SELECT h.*, cl.kode AS claim_kode, cl.lost_report_id, cl.direct_contact,
         r.kode AS report_kode, r.name AS report_name, up.file_key AS image_key,
         inv.kode AS inventory_kode, l.name AS location_name
    FROM handovers h
    JOIN claims cl ON cl.id = h.claim_id
    JOIN reports r ON r.id = h.report_id
    LEFT JOIN uploads up ON up.id = r.image_upload_id
    LEFT JOIN inventory_items inv ON inv.id = h.inventory_item_id
    LEFT JOIN locations l ON l.id = h.meeting_location_id`;

export function findHandoverByKode(kode: string, client?: Queryable, forUpdate = false): Promise<HandoverRow | null> {
  if (!HANDOVER_KODE_RE.test(kode)) return Promise.resolve(null);
  return queryOne<HandoverRow>(`${HANDOVER_SELECT} WHERE h.kode = $1${forUpdate ? " FOR UPDATE OF h" : ""}`, [kode], client);
}

export function findHandoverById(id: string, client?: Queryable): Promise<HandoverRow | null> {
  return queryOne<HandoverRow>(`${HANDOVER_SELECT} WHERE h.id = $1`, [id], client);
}

export function listHandoverRows(where: string, params: unknown[], tail = ""): Promise<HandoverRow[]> {
  return query<HandoverRow>(`${HANDOVER_SELECT} WHERE ${where} ${tail}`, params);
}

export const isParty = (viewer: UserRow, h: Pick<HandoverRow, "owner_id" | "holder_id">) =>
  viewer.id === h.owner_id || viewer.id === h.holder_id;

/** Bentuk `Handover` (api-contract §1.9). */
export function toHandoverDto(h: HandoverRow, viewer: UserRow) {
  const isOwner = viewer.id === h.owner_id;
  const isHolder = viewer.id === h.holder_id;
  return {
    id: h.kode,
    status: h.status,
    statusLabel: labelOf(HANDOVER_STATUS, h.status),
    method: h.method,
    item: { id: h.report_kode, name: h.report_name, image: fileUrl(h.image_key) },
    claimId: h.claim_kode,
    conversationId: h.conversation_id,
    inventoryId: h.inventory_kode,
    scheduledAt: h.scheduled_at?.toISOString() ?? null,
    dateLabel: h.scheduled_at ? longDateLabel(h.scheduled_at) : null,
    timeLabel: h.scheduled_at ? wibTimeLabel(h.scheduled_at) : null,
    location: h.location_name,
    locationId: h.meeting_location_id ? Number(h.meeting_location_id) : null,
    note: h.note,
    myRole: isOwner ? "owner" : isHolder ? "holder" : "admin",
    proposedByMe: h.proposed_by_id === viewer.id,
    canAccept: h.status === "menunggu_konfirmasi" && (isOwner || isHolder) && h.proposed_by_id !== viewer.id,
    canShowQr: h.status === "terjadwal" && isOwner,
    canScan: h.status === "terjadwal" && (isHolder || viewer.role === "admin") && !isOwner,
    qrExpiresAt: isOwner ? (h.qr_expires_at?.toISOString() ?? null) : null,
    completedAt: h.completed_at?.toISOString() ?? null,
    rating: h.rating,
  };
}

export function hashToken(token: string): string {
  return createHash("sha256").update(token).digest("hex");
}

export function newQrToken(): string {
  return randomBytes(24).toString("base64url"); // 192 bit
}

/** Status turunan laporan found (+ lost tertaut) setelah perubahan klaim/serah terima. */
export async function recomputeClaimReports(
  client: Queryable,
  reportIds: (string | null | undefined)[],
): Promise<void> {
  const { minScore } = await loadMatchConfig(client);
  const ids = [...new Set(reportIds.filter((x): x is string => !!x))].sort((a, b) => Number(a) - Number(b));
  for (const id of ids) await recomputeReportStatus(client, id, minScore);
}

/** Direct contact only reserves the item while a mutually accepted appointment is active. */
export async function releaseDirectReservation(client: Queryable, h: HandoverRow): Promise<void> {
  if (h.direct_contact && h.status === "terjadwal") {
    await client.query("UPDATE claims SET status = 'kontak' WHERE id = $1 AND status = 'disetujui'", [h.claim_id]);
  }
}

/**
 * Kedaluwarsa lazy (dievaluasi saat endpoint serah terima dibaca/dipakai):
 *  - `terjadwal` yang lewat jadwal + 24 jam tanpa pindai,
 *  - `menunggu_konfirmasi` yang jadwalnya sudah lewat.
 * Efek: status kedaluwarsa, percakapan kembali `aktif`, inventory kembali `menunggu_pengambilan`,
 * status laporan dihitung ulang, pesan sistem di chat.
 */
export async function expireStaleHandovers(): Promise<void> {
  const stale = await query<{ id: string }>(
    `SELECT id FROM handovers
      WHERE (status = 'terjadwal' AND scheduled_at + make_interval(secs => $1) < now())
         OR (status = 'menunggu_konfirmasi' AND scheduled_at < now())`,
    [SCHEDULE_GRACE_MS / 1000],
  );
  for (const { id } of stale) {
    await withTransaction(async (tx) => {
      const pre = await findHandoverById(id, tx);
      if (!pre) return;
      await lockReports(tx, [pre.report_id, pre.lost_report_id]);
      const { rows } = await tx.query<{ status: HandoverStatus; stale: boolean }>(
        `SELECT status,
                (status = 'terjadwal' AND scheduled_at + make_interval(secs => $2) < now())
             OR (status = 'menunggu_konfirmasi' AND scheduled_at < now()) AS stale
           FROM handovers WHERE id = $1 FOR UPDATE`,
        [id, SCHEDULE_GRACE_MS / 1000],
      );
      if (!rows[0]?.stale) return;
      const wasScheduled = rows[0].status === "terjadwal";
      await tx.query("UPDATE handovers SET status = 'kedaluwarsa', qr_token_hash = NULL WHERE id = $1", [id]);
      if (wasScheduled) await releaseDirectReservation(tx, { ...pre, status: "terjadwal" });
      if (pre.conversation_id) {
        await tx.query(
          "UPDATE conversations SET status = 'aktif' WHERE id = $1 AND status IN ('menunggu_jadwal', 'terjadwal')",
          [pre.conversation_id],
        );
        await addSystemMessage(
          tx,
          pre.conversation_id,
          wasScheduled
            ? "Jadwal serah terima telah kedaluwarsa karena tidak ada pemindaian QR. Silakan ajukan jadwal baru."
            : "Usulan jadwal serah terima kedaluwarsa karena waktunya sudah lewat. Silakan ajukan jadwal baru.",
        );
      }
      if (wasScheduled) {
        await setInventoryStatusForReport(tx, pre.report_id, ["dijadwalkan_diambil"],
          pre.direct_contact ? "tersimpan" : "menunggu_pengambilan", null, "Jadwal serah terima kedaluwarsa.");
      }
      await recomputeClaimReports(tx, [pre.report_id, pre.lost_report_id]);
    });
  }
}

/**
 * Selesaikan serah terima (dipakai scan QR & pengambilan manual admin). Pemanggil WAJIB sudah mengunci
 * laporan (lockReports) lalu baris handover (FOR UPDATE) dan memvalidasi statusnya.
 * Efek: handover & klaim selesai, klaim terbuka lain ditolak otomatis, inventory sudah_diambil,
 * HANYA percakapan transaksi ini dikunci + pesan sistem, status laporan found (+ lost tertaut) selesai.
 * Mengembalikan id laporan yang perlu diproses ulang oleh matching setelah commit.
 */
export async function completeHandover(
  client: Queryable,
  h: HandoverRow,
  verifiedById: string,
  method: "qr" | "admin_manual",
): Promise<string[]> {
  const completedAt = new Date();
  await client.query(
    `UPDATE handovers SET status = 'selesai', method = $2, verified_by_id = $3, completed_at = $4 WHERE id = $1`,
    [h.id, method, verifiedById, completedAt],
  );
  await client.query("UPDATE claims SET status = 'selesai' WHERE id = $1", [h.claim_id]);

  const rejected = await client.query<{ claimant_id: string; kode: string }>(
    `UPDATE claims SET status = 'ditolak', review_note = 'Barang telah diserahkan kepada pemilik terverifikasi.',
            reviewed_at = now()
      WHERE found_report_id = $1 AND status = 'menunggu_verifikasi'
      RETURNING claimant_id, kode`,
    [h.report_id],
  );
  for (const r of rejected.rows) {
    await notify(
      r.claimant_id,
      "claim",
      "Klaim ditolak otomatis",
      `${h.report_name} telah diserahkan kepada pemilik terverifikasi, sehingga klaim ${r.kode} ditutup.`,
      { route: "claim-detail", refId: r.kode },
      client,
    );
  }

  await setInventoryStatusForReport(
    client,
    h.report_id,
    ["tersimpan", "menunggu_pengambilan", "dijadwalkan_diambil"],
    "sudah_diambil",
    verifiedById,
    method === "qr" ? `Diambil pemilik lewat QR ${h.kode}.` : `Diambil pemilik (pencatatan manual admin) ${h.kode}.`,
    "diambil",
  );

  if (h.conversation_id) {
    await client.query("UPDATE conversations SET status = 'selesai', locked_at = $2 WHERE id = $1", [
      h.conversation_id,
      completedAt,
    ]);
    const where = h.location_name ? ` di ${h.location_name}` : "";
    await addSystemMessage(
      client,
      h.conversation_id,
      `Serah terima berhasil diverifikasi pada ${longDateLabel(completedAt)}, ${wibTimeLabel(completedAt)}${where}. ${LOCKED_DONE}`,
    );
  }

  await recomputeClaimReports(client, [h.report_id, h.lost_report_id]);

  for (const uid of [h.owner_id, h.holder_id]) {
    await notify(
      uid,
      "handover",
      "Serah terima selesai",
      `${h.report_name} berhasil diserahkan (${h.kode}).`,
      { route: "handover-complete", refId: h.kode },
      client,
    );
  }
  return [h.report_id, ...(h.lost_report_id ? [h.lost_report_id] : [])];
}
