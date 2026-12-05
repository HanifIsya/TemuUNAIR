import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { listClaimRows, toClaimDtos } from "@/lib/claims";
import { ok, parseQuery, route } from "@/lib/http";
import { PaginationSchema, offsetOf, paged } from "@/lib/pagination";
import { CLAIM_STATUS, type ClaimStatus } from "@/lib/status";

const Query = PaginationSchema.extend({
  role: z.enum(["claimant", "holder", "all"]).default("all"),
  status: z.enum(Object.keys(CLAIM_STATUS) as [ClaimStatus, ...ClaimStatus[]]).optional(),
});

/** GET /api/me/claims — klaim yang saya ajukan dan/atau klaim atas barang yang saya pegang. */
export const GET = route(async (req) => {
  const viewer = await requireUser(req);
  const q = parseQuery(req, Query);
  const params: unknown[] = [viewer.id];
  const where = [
    q.role === "claimant" ? "cl.claimant_id = $1" : q.role === "holder" ? "cl.holder_id = $1" : "(cl.claimant_id = $1 OR cl.holder_id = $1)",
  ];
  if (q.status) {
    params.push(q.status);
    where.push(`cl.status = $${params.length}`);
  }
  params.push(q.limit, offsetOf(q));
  const rows = await listClaimRows(
    where.join(" AND "),
    params,
    `ORDER BY cl.created_at DESC, cl.id DESC LIMIT $${params.length - 1} OFFSET $${params.length}`,
  );
  const total = await listClaimRows(where.join(" AND "), params.slice(0, -2), "");
  return ok(paged(await toClaimDtos(rows, viewer), q, total.length));
});
