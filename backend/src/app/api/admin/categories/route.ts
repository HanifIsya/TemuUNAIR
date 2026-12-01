import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { requireAdmin, requireSuperAdmin } from "@/lib/auth";
import { query, withTransaction } from "@/lib/db";
import { conflict, ok, parseJson, route, unprocessable } from "@/lib/http";
import { slugify, toCategoryDto, type CategoryRow } from "@/lib/categories";

/** GET /api/admin/categories — termasuk yang nonaktif. */
export const GET = route(async (req) => {
  await requireAdmin(req);
  const rows = await query<CategoryRow>("SELECT * FROM categories ORDER BY sort_order, name");
  return ok(rows.map(toCategoryDto));
});

const CreateSchema = z
  .object({
    name: z.string().trim().min(2, "Nama kategori minimal 2 karakter.").max(60),
    sortOrder: z.number().int().min(0).max(999).optional(),
  })
  .strict();

/** POST /api/admin/categories — super admin. Slug dibentuk dari nama; nama/slug duplikat → 409. */
export const POST = route(async (req) => {
  const admin = await requireSuperAdmin(req);
  const body = await parseJson(req, CreateSchema);
  const slug = slugify(body.name);
  if (!slug) throw unprocessable("Data yang dikirim tidak valid.", { issues: [{ path: "name", code: "custom", message: "Nama kategori tidak valid." }] });

  const row = await withTransaction(async (tx) => {
    const dup = await tx.query("SELECT 1 FROM categories WHERE slug = $1 OR lower(name) = lower($2)", [slug, body.name]);
    if (dup.rows.length) throw conflict("Kategori dengan nama/slug ini sudah ada.");
    const { rows } = await tx.query<CategoryRow>(
      `INSERT INTO categories (slug, name, sort_order)
       VALUES ($1, $2, COALESCE($3, (SELECT COALESCE(max(sort_order), 0) + 1 FROM categories WHERE slug <> 'lainnya')))
       RETURNING *`,
      [slug, body.name, body.sortOrder ?? null],
    );
    await logAdminActivity(admin.id, "category.create", { type: "category", ref: rows[0]!.id }, `Menambah kategori ${body.name}`, null, tx);
    return rows[0]!;
  });
  return ok(toCategoryDto(row), 201);
});
