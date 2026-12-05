import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { OUT_OF_SCOPE } from "@/lib/admin-scope";
import { requireAdmin } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { FLAG_STATUS, listFlagRows, toFlagDtos } from "@/lib/flags";
import { forbidden, notFound, ok, parseJson, route } from "@/lib/http";

const PatchSchema = z.object({ status: z.enum(["baru", "ditinjau", "ditolak"]) }).strict();

/** PATCH /api/admin/flags/{id} — admin wilayah laporan yang dilaporkan (super admin bebas). */
export const PATCH = route<{ id: string }>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { id } = await params;
  const { status } = await parseJson(req, PatchSchema);
  if (!/^\d{1,18}$/.test(id)) throw notFound("Laporan informasi tidak ditemukan.");

  await withTransaction(async (tx) => {
    const locked = await tx.query("SELECT id FROM content_flags WHERE id = $1 FOR UPDATE", [id]);
    if (locked.rows.length === 0) throw notFound("Laporan informasi tidak ditemukan.");
    const [flag] = await listFlagRows(admin, ["f.id = $1"], [id], "", tx);
    if (!flag) throw notFound("Laporan informasi tidak ditemukan.");
    if (!flag.can_manage) throw forbidden(OUT_OF_SCOPE);
    await tx.query("UPDATE content_flags SET status = $1 WHERE id = $2", [status, id]);
    await logAdminActivity(admin.id, "flag.review", { type: "flag", ref: id }, `Menandai laporan informasi #${id} sebagai ${FLAG_STATUS[status]}`, { from: flag.status, to: status }, tx);
  });

  const [row] = await listFlagRows(admin, ["f.id = $1"], [id], "");
  return ok((await toFlagDtos([row!], admin))[0]);
});
