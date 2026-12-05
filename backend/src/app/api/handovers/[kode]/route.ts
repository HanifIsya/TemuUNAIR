import { requireUser } from "@/lib/auth";
import { expireStaleHandovers, findHandoverByKode, isParty, toHandoverDto } from "@/lib/handovers";
import { notFound, ok, route } from "@/lib/http";

/** GET /api/handovers/{kode} — pihak terkait / admin. */
export const GET = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  await expireStaleHandovers();
  const h = await findHandoverByKode(kode);
  if (!h || (!isParty(viewer, h) && viewer.role !== "admin")) throw notFound("Serah terima tidak ditemukan.");
  return ok(toHandoverDto(h, viewer));
});
