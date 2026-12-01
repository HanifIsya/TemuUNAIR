import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { loadHandoverForAction } from "@/lib/handover-actions";
import { findHandoverByKode, toHandoverDto } from "@/lib/handovers";
import { conflict, forbidden, ok, parseJson, route } from "@/lib/http";

const RatingSchema = z
  .object({
    rating: z.number().int().min(1).max(5),
    comment: z.string().trim().max(500).optional(),
  })
  .strict();

/** POST /api/handovers/{kode}/rating — pemilik menilai setelah serah terima selesai (sekali). */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const body = await parseJson(req, RatingSchema);
  await withTransaction(async (tx) => {
    const h = await loadHandoverForAction(tx, kode, viewer);
    if (viewer.id !== h.owner_id) throw forbidden("Hanya pemilik barang yang dapat memberi penilaian.");
    if (h.status !== "selesai") throw conflict("Penilaian hanya bisa diberikan setelah serah terima selesai.");
    if (h.rating != null) throw conflict("Serah terima ini sudah dinilai.");
    await tx.query("UPDATE handovers SET rating = $2, rating_comment = $3 WHERE id = $1", [h.id, body.rating, body.comment || null]);
  });
  return ok(toHandoverDto((await findHandoverByKode(kode))!, viewer));
});
