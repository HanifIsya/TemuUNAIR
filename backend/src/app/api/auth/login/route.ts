import { z } from "zod";
import { accountBlockedMessage, signToken } from "@/lib/auth";
import { query } from "@/lib/db";
import { forbidden, ok, parseJson, route, unauthorized } from "@/lib/http";
import { burnPasswordCheck, verifyPassword } from "@/lib/password";
import { findUserById, findUserByNimNip, toUserDto } from "@/lib/users";

const LoginSchema = z.object({
  nimNip: z
    .string({ error: "NIM/NIP wajib diisi." })
    .trim()
    .min(6, "NIM/NIP minimal 6 karakter.")
    .max(32, "NIM/NIP terlalu panjang."),
  password: z
    .string({ error: "Kata sandi wajib diisi." })
    .min(4, "Kata sandi minimal 4 karakter.")
    .max(128, "Kata sandi terlalu panjang."),
  remember: z.boolean().optional().default(false),
  // Hanya petunjuk portal dari UI; tidak pernah memberi role.
  portal: z.enum(["user", "admin"]).optional(),
});

const INVALID = "Identitas atau kata sandi tidak sesuai. Coba kembali.";

export const POST = route(async (req) => {
  const body = await parseJson(req, LoginSchema);

  const found = await findUserByNimNip(body.nimNip);
  const valid = found ? await verifyPassword(body.password, found.password_hash) : await burnPasswordCheck(body.password);
  if (!found || !valid) throw unauthorized(INVALID);

  // Status dicek setelah kata sandi benar supaya tidak membocorkan keberadaan akun.
  if (found.status !== "aktif") throw forbidden(accountBlockedMessage(found.status));
  if (body.portal === "admin" && found.role !== "admin") {
    throw forbidden("Akun ini tidak terdaftar sebagai admin.");
  }

  await query("UPDATE users SET last_login_at = now() WHERE id = $1", [found.id]);
  const user = (await findUserById(found.id))!;
  const { token, expiresAt } = await signToken(user, body.remember);

  return ok({ token, expiresAt: expiresAt.toISOString(), user: toUserDto(user) });
});
