import { query, queryOne, type Queryable } from "./db";
import { messageTimeLabel, relativeDayLabel } from "./format";
import { forbidden, notFound } from "./http";
import { CONVERSATION_STATUS, REPORT_STATUS, labelOf, type ConversationStatus, type ReportStatus } from "./status";
import { fileUrl } from "./uploads";
import { initialsOf, type UserRow } from "./users";

export const OPENING_MESSAGE = "Klaim kepemilikan disetujui. Percakapan ini dibuka untuk mengatur serah terima.";
export const SAFETY_MESSAGE =
  "Panduan aman: lakukan serah terima di area publik kampus (Pos Satpam, lobby, atau Kantor Lost & Found), " +
  "jangan membagikan kata sandi atau kode OTP, hindari transaksi pembayaran, periksa barang sebelum serah terima, " +
  "dan selesaikan dengan memindai QR resmi Temu UNAIR.";

export const LOCKED_DONE = "Percakapan telah dikunci karena serah terima selesai.";
export const LOCKED_CLOSED = "Percakapan telah dikunci karena klaim dibatalkan.";

export async function addSystemMessage(client: Queryable, conversationId: string, text: string): Promise<void> {
  await client.query("INSERT INTO messages (conversation_id, sender_id, kind, body) VALUES ($1, NULL, 'system', $2)", [
    conversationId,
    text,
  ]);
  await client.query("UPDATE conversations SET last_message_at = now() WHERE id = $1", [conversationId]);
}

/** Percakapan 1-1 dengan klaim yang baru disetujui + pesan sistem pembuka & panduan aman. */
export async function createConversationForClaim(
  client: Queryable,
  claim: { id: string; found_report_id: string; claimant_id: string; holder_id: string },
  openingMessage = OPENING_MESSAGE,
): Promise<string> {
  const { rows } = await client.query<{ id: string }>(
    `INSERT INTO conversations (claim_id, report_id, claimant_id, holder_id, status, last_message_at)
     VALUES ($1, $2, $3, $4, 'aktif', now()) RETURNING id`,
    [claim.id, claim.found_report_id, claim.claimant_id, claim.holder_id],
  );
  const id = rows[0]!.id;
  await addSystemMessage(client, id, openingMessage);
  await addSystemMessage(client, id, SAFETY_MESSAGE);
  return id;
}

export interface ConversationRow {
  id: string;
  claim_id: string;
  report_id: string;
  claimant_id: string;
  holder_id: string;
  status: ConversationStatus;
  locked_at: Date | null;
  last_message_at: Date | null;
  created_at: Date;
  claim_kode: string;
  report_kode: string;
  report_name: string;
  report_status: ReportStatus;
  image_key: string | null;
  other_name: string;
  other_faculty: string | null;
  other_avatar: string | null;
  other_role: "user" | "admin";
  last_body: string | null;
  last_kind: "text" | "image" | "system" | null;
  last_at: Date | null;
  unread: string;
  active_handover: string | null;
}

/** `$1` = id penonton. */
const CONVERSATION_SELECT = `
  SELECT c.*, cl.kode AS claim_kode,
         r.kode AS report_kode, r.name AS report_name, r.status AS report_status, up.file_key AS image_key,
         o.name AS other_name, o.faculty AS other_faculty, o.avatar_url AS other_avatar, o.role AS other_role,
         lm.body AS last_body, lm.kind AS last_kind, lm.created_at AS last_at,
         (SELECT count(*) FROM messages m
           WHERE m.conversation_id = c.id AND m.id > COALESCE(cr.last_read_message_id, 0)
             AND (m.sender_id IS NULL OR m.sender_id <> $1)) AS unread,
         (SELECT h.kode FROM handovers h
           WHERE h.conversation_id = c.id AND h.status IN ('menunggu_konfirmasi', 'terjadwal')
           ORDER BY h.id DESC LIMIT 1) AS active_handover
    FROM conversations c
    JOIN claims cl ON cl.id = c.claim_id
    JOIN reports r ON r.id = c.report_id
    LEFT JOIN uploads up ON up.id = r.image_upload_id
    JOIN users o ON o.id = CASE WHEN c.claimant_id = $1 THEN c.holder_id ELSE c.claimant_id END
    LEFT JOIN conversation_reads cr ON cr.conversation_id = c.id AND cr.user_id = $1
    LEFT JOIN LATERAL (
      SELECT body, kind, created_at FROM messages m WHERE m.conversation_id = c.id ORDER BY m.id DESC LIMIT 1
    ) lm ON true`;

export function listConversationRows(viewer: UserRow, status?: string): Promise<ConversationRow[]> {
  const params: unknown[] = [viewer.id];
  let where = "(c.claimant_id = $1 OR c.holder_id = $1)";
  if (status) {
    params.push(status);
    where += ` AND c.status = $${params.length}`;
  }
  return query<ConversationRow>(
    `${CONVERSATION_SELECT} WHERE ${where} ORDER BY COALESCE(c.last_message_at, c.created_at) DESC, c.id DESC`,
    params,
  );
}

/** Percakapan milik penonton (peserta); 404 bila tidak ada, 403 bila bukan peserta. */
export async function getConversationForViewer(id: string, viewer: UserRow, client?: Queryable): Promise<ConversationRow> {
  if (!/^\d{1,18}$/.test(id)) throw notFound("Percakapan tidak ditemukan.");
  const row = await queryOne<ConversationRow>(`${CONVERSATION_SELECT} WHERE c.id = $2`, [viewer.id, id], client);
  if (!row) throw notFound("Percakapan tidak ditemukan.");
  if (row.claimant_id !== viewer.id && row.holder_id !== viewer.id) {
    throw forbidden("Kamu bukan peserta percakapan ini.");
  }
  return row;
}

function previewOf(row: ConversationRow): string {
  if (!row.last_kind) return "";
  if (row.last_kind === "image") return row.last_body ? `📷 ${row.last_body}` : "📷 Foto";
  return (row.last_body ?? "").slice(0, 120);
}

/** Bentuk `Conversation` (api-contract §1.4), dari sudut pandang penonton. */
export function toConversationDto(row: ConversationRow, viewer: UserRow) {
  const isClaimant = row.claimant_id === viewer.id;
  const lastAt = row.last_at ?? row.last_message_at ?? row.created_at;
  return {
    id: row.id,
    name: row.other_name,
    initials: initialsOf(row.other_name),
    affiliation: row.other_faculty ?? (row.other_role === "admin" ? "Petugas Lost & Found" : null),
    itemId: row.report_kode,
    itemName: row.report_name,
    itemImage: fileUrl(row.image_key),
    reportStatus: labelOf(REPORT_STATUS, row.report_status),
    transactionStatus: labelOf(CONVERSATION_STATUS, row.status),
    preview: previewOf(row),
    time: relativeDayLabel(lastAt),
    unread: Number(row.unread),
    reportStatusCode: row.report_status,
    transactionStatusCode: row.status,
    claimId: row.claim_kode,
    myRole: isClaimant ? ("owner" as const) : ("holder" as const),
    avatarUrl: row.other_avatar, // foto profil pengguna — tidak pernah foto barang
    locked: row.locked_at != null,
    lockedAt: row.locked_at?.toISOString() ?? null,
    lastMessageAt: lastAt.toISOString(),
    activeHandoverId: row.active_handover,
  };
}

export interface MessageRow {
  id: string;
  conversation_id: string;
  sender_id: string | null;
  kind: "text" | "image" | "system";
  body: string;
  upload_id: string | null;
  created_at: Date;
  file_key: string | null;
}

/** Bentuk `Message` (api-contract §1.5). */
export function toMessageDto(m: MessageRow, viewer: UserRow) {
  return {
    id: Number(m.id),
    mine: m.sender_id != null && m.sender_id === viewer.id,
    text: m.body,
    time: messageTimeLabel(m.created_at),
    kind: m.kind,
    attachmentUrl: fileUrl(m.file_key),
    createdAt: m.created_at.toISOString(),
  };
}

/**
 * Notifikasi chat digabung: paling banyak SATU notifikasi `chat` belum dibaca per percakapan per penerima;
 * bila sudah ada, isinya diperbarui ke pesan terbaru (dan naik ke atas daftar).
 */
export async function upsertChatNotification(
  client: Queryable,
  recipientId: string,
  conversationId: string,
  title: string,
  body: string,
): Promise<void> {
  const updated = await client.query(
    `UPDATE notifications SET title = $3, body = $4, created_at = now()
      WHERE user_id = $1 AND type = 'chat' AND read_at IS NULL AND link->>'refId' = $2`,
    [recipientId, conversationId, title, body],
  );
  if ((updated.rowCount ?? 0) > 0) return;
  await client.query(
    `INSERT INTO notifications (user_id, type, title, body, link) VALUES ($1, 'chat', $2, $3, $4)`,
    [recipientId, title, body, JSON.stringify({ route: "chat-room", refId: conversationId })],
  );
}
