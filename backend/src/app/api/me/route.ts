import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { ok, parseJson, route, unprocessable } from "@/lib/http";
import { findUserById, toUserDto } from "@/lib/users";

/** GET /api/me — profil pengguna yang sedang login. */
export const GET = route(async (req) => {
  const user = await requireUser(req);
  return ok(toUserDto(user));
});

// Identitas institusi (nama, NIM/NIP, fakultas, prodi, role, lokasi penugasan) hanya-baca.
const READ_ONLY_FIELDS = [
  "name",
  "nimNip",
  "role",
  "isSuperAdmin",
  "civitasType",
  "faculty",
  "studyProgram",
  "position",
  "lokasiPenugasan",
  "status",
] as const;

const PatchMeSchema = z
  .object({
    email: z.email("Format email tidak valid.").max(254).nullable().optional(),
    phone: z
      .string()
      .trim()
      .regex(/^\+?[0-9][0-9 \-]{7,18}$/, "Nomor telepon tidak valid.")
      .nullable()
      .optional(),
    avatarUrl: z.url("URL avatar tidak valid.").max(500).nullable().optional(),
  })
  .strict();

/** PATCH /api/me — hanya email, telepon, dan avatar yang boleh diubah pengguna. */
export const PATCH = route(async (req) => {
  const user = await requireUser(req);

  // Beri pesan yang jelas untuk field identitas sebelum validasi strict.
  const raw = (await req
    .clone()
    .json()
    .catch(() => null)) as Record<string, unknown> | null;
  if (raw && typeof raw === "object") {
    const blocked = READ_ONLY_FIELDS.filter((f) => f in raw);
    if (blocked.length > 0) {
      throw unprocessable("Field identitas tidak dapat diubah.", {
        issues: blocked.map((f) => ({ path: f, code: "read_only", message: "Field ini tidak dapat diubah." })),
      });
    }
  }

  const body = await parseJson(req, PatchMeSchema);
  const sets: string[] = [];
  const params: unknown[] = [];
  const add = (col: string, value: unknown) => {
    params.push(value);
    sets.push(`${col} = $${params.length}`);
  };
  if (body.email !== undefined) add("email", body.email);
  if (body.phone !== undefined) add("phone", body.phone ? body.phone.replace(/[ \-]/g, "") : null);
  if (body.avatarUrl !== undefined) add("avatar_url", body.avatarUrl);

  if (sets.length > 0) {
    params.push(user.id);
    await query(`UPDATE users SET ${sets.join(", ")} WHERE id = $${params.length}`, params);
  }
  const fresh = (await findUserById(user.id))!;
  return ok(toUserDto(fresh));
});
