import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { getConversationForViewer } from "@/lib/conversations";
import { query, queryOne } from "@/lib/db";
import { noContent, parseJson, route, unprocessable } from "@/lib/http";

const ReadSchema = z.object({ lastMessageId: z.number().int().positive() }).strict();

/** POST /api/conversations/{id}/read — tandai dibaca sampai pesan tertentu (+ notifikasi chat percakapan ini). */
export const POST = route<{ id: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { id } = await params;
  const { lastMessageId } = await parseJson(req, ReadSchema);
  const conv = await getConversationForViewer(id, viewer);
  const msg = await queryOne("SELECT 1 FROM messages WHERE id = $1 AND conversation_id = $2", [lastMessageId, conv.id]);
  if (!msg) {
    throw unprocessable("Data yang dikirim tidak valid.", {
      issues: [{ path: "lastMessageId", code: "custom", message: "Pesan tidak ada di percakapan ini." }],
    });
  }
  await query(
    `INSERT INTO conversation_reads (conversation_id, user_id, last_read_message_id) VALUES ($1, $2, $3)
     ON CONFLICT (conversation_id, user_id) DO UPDATE
       SET last_read_message_id = GREATEST(conversation_reads.last_read_message_id, EXCLUDED.last_read_message_id), updated_at = now()`,
    [conv.id, viewer.id, lastMessageId],
  );
  await query(
    `UPDATE notifications SET read_at = now()
      WHERE user_id = $1 AND type = 'chat' AND read_at IS NULL AND link->>'refId' = $2`,
    [viewer.id, conv.id],
  );
  return noContent();
});
