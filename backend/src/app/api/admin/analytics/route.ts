import { z } from "zod";
import { PERIODS, computeAnalytics, resolvePeriod } from "@/lib/analytics";
import { requireAdmin } from "@/lib/auth";
import { pool } from "@/lib/db";
import { ok, parseQuery, route } from "@/lib/http";
import { loadMatchConfig } from "@/lib/matching/engine";

const Query = z.object({
  period: z.enum(PERIODS).default("30d"),
  from: z.iso.date().optional(),
  to: z.iso.date().optional(),
  locationId: z.coerce.number().int().positive().optional(),
});

/** GET /api/admin/analytics — indikator README §6.4 dari data nyata (definisi: src/lib/analytics.ts). */
export const GET = route(async (req) => {
  await requireAdmin(req);
  const q = parseQuery(req, Query);
  const range = resolvePeriod(q.period, q.from, q.to);
  const { minScore } = await loadMatchConfig(pool());
  return ok(await computeAnalytics(range, { locationId: q.locationId ? String(q.locationId) : null, minScore }));
});
