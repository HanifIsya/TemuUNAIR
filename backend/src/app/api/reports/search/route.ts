import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { ok, parseQuery, route } from "@/lib/http";
import { searchReports } from "@/lib/matching/search";
import { PaginationSchema } from "@/lib/pagination";
import { COLORS, PUBLIC_REPORT_STATUSES, type ColorCode } from "@/lib/status";

const SearchQuery = PaginationSchema.extend({
  q: z.string().trim().min(2).max(200),
  type: z.enum(["lost", "found"]).optional(),
  categoryId: z.coerce.number().int().positive().optional(),
  colorCode: z.enum(Object.keys(COLORS) as [ColorCode, ...ColorCode[]]).optional(),
  locationId: z.coerce.number().int().positive().optional(),
  dateFrom: z.iso.date().optional(),
  dateTo: z.iso.date().optional(),
  status: z.enum(PUBLIC_REPORT_STATUSES as [string, ...string[]]).optional(),
  // relevance = TF-IDF menurun (default); recent = laporan terbaru dulu.
  sort: z.enum(["relevance", "recent"]).default("relevance"),
});

/**
 * GET /api/reports/search — pencarian deskripsi bebas (metode ML #1).
 * Kueri dipecah menjadi token kanonik (sinonim ID↔EN, frasa) lalu dinilai TF-IDF;
 * hasil diurutkan menurut relevansi (`searchScore` 0–100) atau terbaru (`sort=recent`).
 * Hanya laporan publik, tidak pernah mencari di ciri_khusus/nomor_seri.
 */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const q = parseQuery(req, SearchQuery);
  return ok(await searchReports(viewer, q));
});
