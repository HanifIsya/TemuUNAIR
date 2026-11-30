import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireAdmin, requireSuperAdmin } from "@/lib/auth";
import { pool, withTransaction } from "@/lib/db";
import { ok, parseJson, route, unprocessable } from "@/lib/http";
import { toMatchConfigDto } from "@/lib/matching/dto";
import { MATCHING_LOCK_KEY, loadMatchConfig, recomputeAllMatches } from "@/lib/matching/engine";

/** GET /api/admin/match-config — semua admin boleh membaca. */
export const GET = route(async (req) => {
  await requireAdmin(req);
  return ok(toMatchConfigDto(await loadMatchConfig(pool())));
});

const weight = z.number().min(0).max(1);
const ConfigSchema = z
  .object({
    minScore: z.number().int().min(50, "minScore minimal 50.").max(95, "minScore maksimal 95."),
    highScore: z.number().int().min(51).max(100),
    weights: z
      .object({ semantic: weight, attribute: weight, visual: weight, location: weight, time: weight })
      .strict(),
    dateWindowDays: z.number().int().min(1).max(365),
  })
  .strict();

/**
 * PUT /api/admin/match-config — super admin. Menyimpan konfigurasi lalu menghitung ulang SEMUA match
 * (skor, band, status turunan, notifikasi untuk pasangan yang kini memenuhi syarat).
 */
export const PUT = route(async (req) => {
  const admin = await requireSuperAdmin(req);
  const body = await parseJson(req, ConfigSchema);

  const issues: { path: string; code: string; message: string }[] = [];
  if (body.highScore <= body.minScore) {
    issues.push({ path: "highScore", code: "custom", message: "highScore harus lebih besar dari minScore." });
  }
  const total = Object.values(body.weights).reduce((a, b) => a + b, 0);
  if (Math.abs(total - 1) > 0.001) {
    issues.push({ path: "weights", code: "custom", message: `Total bobot harus 1 (sekarang ${total.toFixed(3)}).` });
  }
  if (issues.length) throw unprocessable("Data yang dikirim tidak valid.", { issues });

  const result = await withTransaction(async (tx) => {
    await tx.query("SELECT pg_advisory_xact_lock($1)", [MATCHING_LOCK_KEY]);
    const before = await loadMatchConfig(tx);
    const w = body.weights;
    await tx.query(
      `UPDATE match_config SET min_score = $1, high_score = $2, w_semantic = $3, w_attribute = $4, w_visual = $5,
              w_location = $6, w_time = $7, date_window_days = $8, updated_by_id = $9, updated_at = now()
        WHERE id = 1`,
      [body.minScore, body.highScore, w.semantic, w.attribute, w.visual, w.location, w.time, body.dateWindowDays, admin.id],
    );
    const recompute = await recomputeAllMatches(tx, { notify: true });
    await logAdminActivity(
      admin.id,
      "match_config.update",
      { type: "match_config", ref: "1" },
      before.minScore !== body.minScore
        ? `Mengubah ambang matching menjadi ${body.minScore}%`
        : "Memperbarui konfigurasi matching",
      { before: { minScore: before.minScore, highScore: before.highScore, weights: before.weights }, after: body, recompute },
      tx,
    );
    return recompute;
  });

  return ok({ ...toMatchConfigDto(await loadMatchConfig(pool())), recomputed: result });
});
