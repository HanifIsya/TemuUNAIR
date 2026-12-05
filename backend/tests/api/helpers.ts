import { SignJWT } from "jose";
import { inject } from "vitest";
import { DEMO_ACCOUNTS } from "../../scripts/lib/seed";

export { DEMO_ACCOUNTS };

export interface ApiResult<T = any> {
  status: number;
  headers: Headers;
  body: T;
}

export async function api<T = any>(
  method: string,
  path: string,
  opts: { token?: string; json?: unknown; rawBody?: string; headers?: Record<string, string> } = {},
): Promise<ApiResult<T>> {
  const headers: Record<string, string> = { ...opts.headers };
  if (opts.token) headers.Authorization = `Bearer ${opts.token}`;
  let body: string | undefined;
  if (opts.json !== undefined) {
    headers["Content-Type"] = "application/json";
    body = JSON.stringify(opts.json);
  } else if (opts.rawBody !== undefined) {
    headers["Content-Type"] = "application/json";
    body = opts.rawBody;
  }
  const res = await fetch(`${inject("baseUrl")}${path}`, { method, headers, body });
  const text = await res.text();
  let parsed: unknown = null;
  if (text) {
    try {
      parsed = JSON.parse(text);
    } catch {
      parsed = text;
    }
  }
  return { status: res.status, headers: res.headers, body: parsed as T };
}

export async function login(account: { nimNip: string; password: string }, extra: Record<string, unknown> = {}) {
  const res = await api("POST", "/api/auth/login", { json: { ...account, ...extra } });
  if (res.status !== 200) throw new Error(`Login ${account.nimNip} gagal: ${res.status} ${JSON.stringify(res.body)}`);
  return res.body.data as { token: string; expiresAt: string; user: { id: number; role: string } };
}

/** Membuat JWT dengan rahasia server (untuk menguji token kedaluwarsa / klaim palsu). */
export async function craftToken(claims: {
  sub: string;
  role?: string;
  tv?: number;
  expSecondsFromNow?: number;
  secret?: string;
  issuer?: string;
}) {
  const now = Math.floor(Date.now() / 1000);
  return new SignJWT({ role: claims.role ?? "user", sa: false, tv: claims.tv ?? 0 })
    .setProtectedHeader({ alg: "HS256", typ: "JWT" })
    .setSubject(claims.sub)
    .setIssuer(claims.issuer ?? "temuunair")
    .setAudience("temuunair-app")
    .setIssuedAt(now - 3600)
    .setExpirationTime(now + (claims.expSecondsFromNow ?? 3600))
    .sign(new TextEncoder().encode(claims.secret ?? inject("jwtSecret")));
}

/** PNG 1×1 valid. */
export const PNG_1PX = Buffer.from(
  "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==",
  "base64",
);

/** Unggah berkas multipart (tanpa Content-Type manual supaya boundary diisi fetch). */
export async function uploadFile(
  token: string | undefined,
  opts: { purpose?: string; bytes?: Uint8Array; filename?: string; type?: string; omitFile?: boolean } = {},
): Promise<ApiResult> {
  const form = new FormData();
  if (opts.purpose !== undefined) form.set("purpose", opts.purpose);
  if (!opts.omitFile) {
    const bytes = opts.bytes ?? PNG_1PX;
    form.set("file", new Blob([new Uint8Array(bytes)], { type: opts.type ?? "image/png" }), opts.filename ?? "foto.png");
  }
  const res = await fetch(`${inject("baseUrl")}/api/uploads`, {
    method: "POST",
    headers: token ? { Authorization: `Bearer ${token}` } : {},
    body: form,
  });
  const text = await res.text();
  return { status: res.status, headers: res.headers, body: text ? JSON.parse(text) : null };
}

/** GET mentah (untuk berkas biner). */
export async function rawGet(path: string, token?: string) {
  return fetch(`${inject("baseUrl")}${path}`, { headers: token ? { Authorization: `Bearer ${token}` } : {} });
}

export interface MetaIds {
  category: (name: string) => number;
  location: (name: string) => number;
}

/** Ambil id kategori/lokasi dari /api/meta berdasarkan nama. */
export async function metaIds(token: string): Promise<MetaIds> {
  const meta = (await api("GET", "/api/meta", { token })).body.data;
  const find = (list: { id: number; name: string }[], name: string) => {
    const hit = list.find((x) => x.name === name);
    if (!hit) throw new Error(`Tidak ada di meta: ${name}`);
    return hit.id;
  };
  return {
    category: (n) => find(meta.categories, n),
    location: (n) => find(meta.locations, n),
  };
}

let uniq = 0;
/** String unik untuk menandai data uji. */
export const unique = (prefix: string) => `${prefix}-${Date.now().toString(36)}${(uniq++).toString(36)}`;

/**
 * Akses langsung ke database UJI — hanya untuk mensimulasikan waktu berlalu (mis. QR kedaluwarsa).
 * Jangan dipakai untuk menyiapkan data yang seharusnya lewat API.
 */
export async function testDb<T>(fn: (c: import("pg").Client) => Promise<T>): Promise<T> {
  const { Client } = await import("pg");
  const c = new Client({ connectionString: inject("dbUrl") });
  await c.connect();
  try {
    return await fn(c);
  } finally {
    await c.end();
  }
}

/** Tanggal WIB (offset hari) 'YYYY-MM-DD'. */
export const wibDate = (offsetDays = 0) => new Date(Date.now() + 7 * 3600_000 + offsetDays * 86_400_000).toISOString().slice(0, 10);
