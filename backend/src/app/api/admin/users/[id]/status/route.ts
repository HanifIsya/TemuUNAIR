import { z } from "zod";
import { logAdminActivity } from "@/lib/activity";
import { adminUserDetail } from "@/lib/admin-users";
import { requireAdmin } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { conflict, forbidden, notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { ACCOUNT_STATUS } from "@/lib/status";
import { findUserById } from "@/lib/users";

const StatusSchema = z
  .object({
    status: z.enum(["aktif", "ditangguhkan", "diblokir"]),
    reason: z.string().trim().max(500).optional(),
  })
  .strict();

/**
 * POST /api/admin/users/{id}/status — aktif | ditangguhkan | diblokir.
 * Alasan wajib selain aktif; ditangguhkan/diblokir menaikkan token_version (semua sesi berakhir).
 * Tidak bisa mengubah status diri sendiri (409); mengubah status akun admin lain hanya super admin (403).
 */
export const POST = route<{ id: string }>(async (req, { params }) => {
  const admin = await requireAdmin(req);
  const { id } = await params;
  const body = await parseJson(req, StatusSchema);
  if (!/^\d{1,18}$/.test(id)) throw notFound("Pengguna tidak ditemukan.");
  if (body.status !== "aktif" && (!body.reason || body.reason.length < 5)) {
    throw unprocessable("Data yang dikirim tidak valid.", {
      issues: [{ path: "reason", code: "required", message: "Alasan (min. 5 karakter) wajib untuk menangguhkan/memblokir akun." }],
    });
  }

  await withTransaction(async (tx) => {
    const target = await findUserById(id, tx);
    if (!target) throw notFound("Pengguna tidak ditemukan.");
    if (target.id === admin.id) throw conflict("Kamu tidak dapat mengubah status akunmu sendiri.");
    if (target.role === "admin" && !admin.is_super_admin) throw forbidden("Hanya super admin yang dapat mengubah status akun admin.");
    if (target.status === body.status) return;
    await tx.query(
      `UPDATE users SET status = $1, status_reason = $2,
              token_version = token_version + CASE WHEN $1 = 'aktif' THEN 0 ELSE 1 END
        WHERE id = $3`,
      [body.status, body.status === "aktif" ? null : body.reason, target.id],
    );
    await logAdminActivity(
      admin.id,
      `user.${body.status === "aktif" ? "activate" : body.status === "ditangguhkan" ? "suspend" : "block"}`,
      { type: "user", ref: target.id },
      `Mengubah status akun ${target.name} menjadi ${ACCOUNT_STATUS[body.status]}`,
      { from: target.status, to: body.status, reason: body.reason ?? null },
      tx,
    );
  });

  return ok(await adminUserDetail(id));
});
