import { requireUser } from "@/lib/auth";
import { query, queryOne } from "@/lib/db";
import { ok, route } from "@/lib/http";
import { listLocationsWithPath } from "@/lib/locations";
import {
  ACCOUNT_STATUS,
  CLAIM_STATUS,
  COLORS,
  CONDITION,
  CONVERSATION_STATUS,
  HANDOVER_STATUS,
  INVENTORY_STATUS,
  MATCH_BAND,
  REPORT_SOURCE,
  REPORT_STATUS,
} from "@/lib/status";

const toList = (map: Record<string, string>) => Object.entries(map).map(([code, label]) => ({ code, label }));

/** GET /api/meta — data dropdown & label status untuk FE. */
export const GET = route(async (req) => {
  await requireUser(req);
  const [categories, locations, config] = await Promise.all([
    query<{ id: string; slug: string; name: string }>(
      "SELECT id, slug, name FROM categories WHERE active ORDER BY sort_order, name",
    ),
    listLocationsWithPath(),
    queryOne<{ min_score: number }>("SELECT min_score FROM match_config WHERE id = 1"),
  ]);

  return ok({
    categories: categories.map((c) => ({ id: Number(c.id), slug: c.slug, name: c.name })),
    colors: toList(COLORS),
    locations: locations.map((l) => ({
      id: Number(l.id),
      parentId: l.parent_id ? Number(l.parent_id) : null,
      name: l.name,
      path: l.path,
      kind: l.kind,
      isMeetingPoint: l.is_meeting_point,
      isStorage: l.is_storage,
    })),
    meetingPoints: locations.filter((l) => l.is_meeting_point).map((l) => ({ id: Number(l.id), name: l.name })),
    conditions: toList(CONDITION),
    sources: toList(REPORT_SOURCE),
    suggestedKeywords: categories.filter((c) => c.slug !== "lainnya").slice(0, 5).map((c) => c.name),
    statusLabels: {
      report: REPORT_STATUS,
      claim: CLAIM_STATUS,
      handover: HANDOVER_STATUS,
      inventory: INVENTORY_STATUS,
      conversation: CONVERSATION_STATUS,
      account: ACCOUNT_STATUS,
      matchBand: MATCH_BAND,
    },
    matchMinScore: config?.min_score ?? 75,
  });
});
