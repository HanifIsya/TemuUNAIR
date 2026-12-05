import { requireUser } from "@/lib/auth";
import { canViewClaim, findClaimByKode, toClaimDto } from "@/lib/claims";
import { notFound, ok, route } from "@/lib/http";

/** GET /api/claims/{kode} — pengklaim / holder / admin; field sensitif sesuai api-contract §1.8. */
export const GET = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const claim = await findClaimByKode(kode);
  if (!claim || !canViewClaim(viewer, claim)) throw notFound("Klaim tidak ditemukan.");
  return ok(await toClaimDto(claim, viewer));
});
