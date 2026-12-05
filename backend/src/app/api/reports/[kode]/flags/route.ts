import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { queryOne } from "@/lib/db";
import { conflict, ok, parseJson, route } from "@/lib/http";
import { getVisibleReport } from "@/lib/reports";

const FlagSchema = z
  .object({ reason: z.string().trim().min(10, "Alasan minimal 10 karakter.").max(1000) })
  .strict();

/** POST /api/reports/{kode}/flags — "Laporkan informasi" mencurigakan. */
export const POST = route<{ kode: string }>(async (req, { params }) => {
  const viewer = await requireUser(req);
  const { kode } = await params;
  const { reason } = await parseJson(req, FlagSchema);
  const report = await getVisibleReport(kode, viewer);

  const existing = await queryOne(
    "SELECT 1 FROM content_flags WHERE report_id = $1 AND reporter_id = $2 AND status = 'baru'",
    [report.id, viewer.id],
  );
  if (existing) throw conflict("Kamu sudah melaporkan laporan ini dan sedang ditinjau petugas.");

  const flag = await queryOne<{ id: string; status: string }>(
    "INSERT INTO content_flags (report_id, reporter_id, reason) VALUES ($1, $2, $3) RETURNING id, status",
    [report.id, viewer.id, reason],
  );
  return ok({ id: Number(flag!.id), status: flag!.status }, 201);
});
