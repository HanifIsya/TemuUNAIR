import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { listConversationRows, toConversationDto } from "@/lib/conversations";
import { expireStaleHandovers } from "@/lib/handovers";
import { ok, parseQuery, route } from "@/lib/http";

const Query = z.object({ status: z.enum(["aktif", "menunggu_jadwal", "terjadwal", "selesai", "ditutup"]).optional() });

/** GET /api/conversations — percakapan transaksi milik penonton, urut pesan terbaru. */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const q = parseQuery(req, Query);
  await expireStaleHandovers();
  const rows = await listConversationRows(viewer, q.status);
  return ok(rows.map((r) => toConversationDto(r, viewer)));
});
