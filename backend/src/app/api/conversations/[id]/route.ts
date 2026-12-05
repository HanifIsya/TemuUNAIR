import { requireUser } from "@/lib/auth";
import { getConversationForViewer, toConversationDto } from "@/lib/conversations";
import { expireStaleHandovers } from "@/lib/handovers";
import { ok, route } from "@/lib/http";

/** GET /api/conversations/{id} — hanya peserta (403 selain itu). */
export const GET = route<{ id: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { id } = await params;
  await expireStaleHandovers();
  return ok(toConversationDto(await getConversationForViewer(id, viewer), viewer));
});
