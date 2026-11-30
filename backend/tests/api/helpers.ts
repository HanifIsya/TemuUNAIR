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
