import { SignJWT, jwtVerify, errors as joseErrors } from "jose";
import type { NextRequest } from "next/server";
import { env } from "./env";
import { forbidden, HttpError, unauthorized } from "./http";
import { findUserById, type UserRow } from "./users";

const ISSUER = "temuunair";
const AUDIENCE = "temuunair-app";
const ALG = "HS256";

export const TOKEN_TTL_SHORT_SECONDS = 12 * 60 * 60; // 12 jam
export const TOKEN_TTL_REMEMBER_SECONDS = 30 * 24 * 60 * 60; // 30 hari

export interface TokenClaims {
  sub: string;
  role: "user" | "admin";
  sa: boolean;
  tv: number;
}

function secretKey(): Uint8Array {
  return new TextEncoder().encode(env().JWT_SECRET);
}

export async function signToken(
  user: Pick<UserRow, "id" | "role" | "is_super_admin" | "token_version">,
  remember: boolean,
): Promise<{ token: string; expiresAt: Date }> {
  const ttl = remember ? TOKEN_TTL_REMEMBER_SECONDS : TOKEN_TTL_SHORT_SECONDS;
  const expiresAt = new Date(Date.now() + ttl * 1000);
  const token = await new SignJWT({ role: user.role, sa: user.is_super_admin, tv: user.token_version })
    .setProtectedHeader({ alg: ALG, typ: "JWT" })
    .setSubject(String(user.id))
    .setIssuer(ISSUER)
    .setAudience(AUDIENCE)
    .setIssuedAt()
    .setExpirationTime(Math.floor(expiresAt.getTime() / 1000))
    .sign(secretKey());
  return { token, expiresAt };
}

/** Verifikasi tanda tangan + masa berlaku. Melempar 401 bila tidak valid. */
export async function verifyToken(token: string): Promise<TokenClaims> {
  try {
    const { payload } = await jwtVerify(token, secretKey(), {
      issuer: ISSUER,
      audience: AUDIENCE,
      algorithms: [ALG],
    });
    if (typeof payload.sub !== "string" || !/^\d+$/.test(payload.sub) || typeof payload.tv !== "number") {
      throw unauthorized("Token tidak valid.");
    }
    return {
      sub: payload.sub,
      role: payload.role === "admin" ? "admin" : "user",
      sa: payload.sa === true,
      tv: payload.tv,
    };
  } catch (err) {
    if (err instanceof joseErrors.JWTExpired) throw unauthorized("Sesi telah berakhir. Silakan masuk kembali.");
    if (err instanceof HttpError) throw err;
    throw unauthorized("Token tidak valid.");
  }
}

function bearerToken(req: NextRequest): string | null {
  const header = req.headers.get("authorization");
  if (!header) return null;
  const match = /^Bearer\s+(\S+)$/i.exec(header.trim());
  return match?.[1] ?? null;
}

/**
 * Wajib login. Role, status akun, dan token_version selalu dibaca ulang dari DB —
 * nilai di token tidak dipercaya untuk otorisasi.
 */
export async function requireUser(req: NextRequest): Promise<UserRow> {
  const token = bearerToken(req);
  if (!token) throw unauthorized();
  const claims = await verifyToken(token);
  const user = await findUserById(claims.sub);
  if (!user || user.token_version !== claims.tv) {
    throw unauthorized("Sesi telah berakhir. Silakan masuk kembali.");
  }
  if (user.status !== "aktif") throw forbidden(accountBlockedMessage(user.status));
  return user;
}

/** Wajib login sebagai admin (role dibaca dari DB). */
export async function requireAdmin(req: NextRequest): Promise<UserRow> {
  const user = await requireUser(req);
  if (user.role !== "admin") throw forbidden("Halaman ini khusus admin Lost & Found.");
  return user;
}

/** Wajib super admin (untuk kategori & konfigurasi matching). */
export async function requireSuperAdmin(req: NextRequest): Promise<UserRow> {
  const user = await requireAdmin(req);
  if (!user.is_super_admin) throw forbidden("Hanya super admin yang dapat melakukan aksi ini.");
  return user;
}

export function accountBlockedMessage(status: string): string {
  return status === "diblokir"
    ? "Akun diblokir. Hubungi petugas Lost & Found."
    : "Akun ditangguhkan. Hubungi petugas Lost & Found.";
}

/**
 * Auth opsional: kembalikan user bila Bearer valid & akun aktif, selain itu null (tidak melempar).
 * Dipakai untuk berkas private yang harus menjawab 404 (bukan 401) kepada pihak tak berwenang.
 */
export async function optionalUser(req: NextRequest): Promise<UserRow | null> {
  try {
    return await requireUser(req);
  } catch {
    return null;
  }
}
