import { z } from "zod";
import { requireUser } from "@/lib/auth";
import {
  LOCKED_CLOSED,
  LOCKED_DONE,
  getConversationForViewer,
  toMessageDto,
  upsertChatNotification,
  type MessageRow,
} from "@/lib/conversations";
import { query, withTransaction } from "@/lib/db";
import { conflict, ok, parseJson, parseQuery, route, unprocessable } from "@/lib/http";

const MESSAGE_SELECT = `SELECT m.*, u.file_key FROM messages m LEFT JOIN uploads u ON u.id = m.upload_id`;

const ListQuery = z
  .object({
    before: z.coerce.number().int().positive().optional(),
    after: z.coerce.number().int().min(0).optional(),
    limit: z.coerce.number().int().min(1).max(100).default(50),
  })
  .refine((q) => q.before == null || q.after == null, { message: "Gunakan salah satu: before atau after." });

/**
 * GET /api/conversations/{id}/messages — urutan naik.
 *  - tanpa parameter: `limit` pesan terbaru;
 *  - `before=<id>`: pesan lebih lama (scroll ke atas), hasMore = masih ada yang lebih lama;
 *  - `after=<id>`: pesan baru sejak id itu (polling), hasMore = masih ada yang lebih baru.
 * Riwayat tetap bisa dibaca walau percakapan terkunci.
 */
export const GET = route<{ id: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { id } = await params;
  const q = parseQuery(req, ListQuery);
  const conv = await getConversationForViewer(id, viewer);

  let rows: MessageRow[];
  if (q.after != null) {
    rows = await query<MessageRow>(`${MESSAGE_SELECT} WHERE m.conversation_id = $1 AND m.id > $2 ORDER BY m.id ASC LIMIT $3`, [
      conv.id,
      q.after,
      q.limit + 1,
    ]);
  } else {
    const desc = await query<MessageRow>(
      `${MESSAGE_SELECT} WHERE m.conversation_id = $1 ${q.before != null ? "AND m.id < $3" : ""} ORDER BY m.id DESC LIMIT $2`,
      q.before != null ? [conv.id, q.limit + 1, q.before] : [conv.id, q.limit + 1],
    );
    rows = desc;
  }
  const hasMore = rows.length > q.limit;
  rows = rows.slice(0, q.limit);
  if (q.after == null) rows.reverse();
  return ok({ items: rows.map((m) => toMessageDto(m, viewer)), hasMore });
});

const SendSchema = z
  .object({
    text: z.string().trim().max(2000, "Pesan maksimal 2000 karakter.").optional().default(""),
    attachmentUploadId: z.number().int().positive().nullable().optional(),
  })
  .strict();

/** POST /api/conversations/{id}/messages — 409 bila percakapan terkunci (selesai) atau ditutup. */
export const POST = route<{ id: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { id } = await params;
  const body = await parseJson(req, SendSchema);
  if (!body.text && !body.attachmentUploadId) {
    throw unprocessable("Data yang dikirim tidak valid.", {
      issues: [{ path: "text", code: "required", message: "Tulis pesan atau lampirkan foto." }],
    });
  }

  const messageId = await withTransaction(async (tx) => {
    const conv = await getConversationForViewer(id, viewer, tx);
    const { rows: lock } = await tx.query<{ status: string }>("SELECT status FROM conversations WHERE id = $1 FOR UPDATE", [conv.id]);
    const status = lock[0]!.status;
    if (status === "selesai") throw conflict(LOCKED_DONE);
    if (status === "ditutup") throw conflict(LOCKED_CLOSED);

    if (body.attachmentUploadId) {
      const { rows } = await tx.query(
        "SELECT 1 FROM uploads WHERE id = $1 AND owner_id = $2 AND purpose = 'chat'",
        [body.attachmentUploadId, viewer.id],
      );
      if (rows.length === 0) {
        throw unprocessable("Data yang dikirim tidak valid.", {
          issues: [{ path: "attachmentUploadId", code: "custom", message: "Lampiran harus diunggah olehmu dengan purpose=chat." }],
        });
      }
    }
    const { rows } = await tx.query<{ id: string }>(
      `INSERT INTO messages (conversation_id, sender_id, kind, body, upload_id) VALUES ($1, $2, $3, $4, $5) RETURNING id`,
      [conv.id, viewer.id, body.attachmentUploadId ? "image" : "text", body.text, body.attachmentUploadId ?? null],
    );
    const msgId = rows[0]!.id;
    await tx.query("UPDATE conversations SET last_message_at = now() WHERE id = $1", [conv.id]);
    // Pengirim otomatis "sudah membaca" sampai pesannya sendiri.
    await tx.query(
      `INSERT INTO conversation_reads (conversation_id, user_id, last_read_message_id) VALUES ($1, $2, $3)
       ON CONFLICT (conversation_id, user_id) DO UPDATE
         SET last_read_message_id = GREATEST(conversation_reads.last_read_message_id, EXCLUDED.last_read_message_id), updated_at = now()`,
      [conv.id, viewer.id, msgId],
    );
    const recipient = conv.claimant_id === viewer.id ? conv.holder_id : conv.claimant_id;
    const firstName = viewer.name.trim().split(/\s+/)[0] ?? viewer.name;
    await upsertChatNotification(tx, recipient, conv.id, `Pesan dari ${firstName}`, body.text ? body.text.slice(0, 120) : "📷 Foto");
    return msgId;
  });

  const [row] = await query<MessageRow>(`${MESSAGE_SELECT} WHERE m.id = $1`, [messageId]);
  return ok(toMessageDto(row!, viewer), 201);
});
