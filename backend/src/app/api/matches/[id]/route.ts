import { requireUser } from "@/lib/auth";
import { pool } from "@/lib/db";
import { notFound, ok, route } from "@/lib/http";
import { findMatchById, toMatchDto, userCanSeeMatch } from "@/lib/matching/dto";
import { loadMatchConfig } from "@/lib/matching/engine";

/** GET /api/matches/{id} — perbandingan dua laporan (README §7.5) tanpa data sensitif. */
export const GET = route<{ id: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { id } = await params;
  const match = await findMatchById(id);
  if (!match) throw notFound("Hasil matching tidak ditemukan.");
  if (viewer.role !== "admin") {
    const { minScore } = await loadMatchConfig(pool());
    if (!(await userCanSeeMatch(viewer, match, minScore))) throw notFound("Hasil matching tidak ditemukan.");
  }
  return ok(await toMatchDto(match, viewer));
});
