import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireSuperAdmin } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { conflict, notFound, ok, parseJson, route } from "@/lib/http";
import { toCategoryDto, type CategoryRow } from "@/lib/categories";

const PatchSchema = z
  .object({
    name: z.string().trim().min(2).max(60).optional(),
    sortOrder: z.number().int().min(0).max(999).optional(),
    active: z.boolean().optional(),
  })
  .strict();

/**
 * PATCH /api/admin/categories/{id} — super admin. Tidak ada DELETE (laporan lama tetap merujuk);
 * kategori "Lainnya" tidak bisa dinonaktifkan; slug tidak berubah saat nama diganti.
 */
export const PATCH = route<{ id: string }>(async (req, { params }) => {
  const admin = await requireSuperAdmin(req);
  const { id } = await params;
  const body = await parseJson(req, PatchSchema);
  if (!/^\d{1,18}$/.test(id)) throw notFound("Kategori tidak ditemukan.");

  const row = await withTransaction(async (tx) => {
    const { rows } = await tx.query<CategoryRow>("SELECT * FROM categories WHERE id = $1 FOR UPDATE", [id]);
    const cat = rows[0];
    if (!cat) throw notFound("Kategori tidak ditemukan.");
    if (cat.slug === "lainnya" && body.active === false) throw conflict("Kategori Lainnya tidak dapat dinonaktifkan.");
    if (body.name && body.name.toLowerCase() !== cat.name.toLowerCase()) {
      const dup = await tx.query("SELECT 1 FROM categories WHERE lower(name) = lower($1) AND id <> $2", [body.name, id]);
      if (dup.rows.length) throw conflict("Kategori dengan nama ini sudah ada.");
    }
    const { rows: updated } = await tx.query<CategoryRow>(
      `UPDATE categories SET name = COALESCE($1, name), sort_order = COALESCE($2, sort_order), active = COALESCE($3, active)
        WHERE id = $4 RETURNING *`,
      [body.name ?? null, body.sortOrder ?? null, body.active ?? null, id],
    );
    await logAdminActivity(admin.id, "category.update", { type: "category", ref: id }, `Memperbarui kategori ${updated[0]!.name}`, body, tx);
    return updated[0]!;
  });
  return ok(toCategoryDto(row));
});
