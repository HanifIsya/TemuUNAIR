import { NextResponse, type NextRequest } from "next/server";
import { parseOrigins } from "./lib/env";

/**
 * CORS untuk Flutter web. Origin yang diizinkan dibaca dari CORS_ORIGINS (pisah koma).
 * Auth memakai header Bearer (bukan cookie), jadi tidak perlu Allow-Credentials.
 */
const ALLOW_METHODS = "GET,POST,PUT,PATCH,DELETE,OPTIONS";
const ALLOW_HEADERS = "Authorization,Content-Type";

function allowedOrigin(origin: string | null): string | null {
  if (!origin) return null;
  const list = parseOrigins(process.env.CORS_ORIGINS ?? "");
  return list.includes(origin) ? origin : null;
}

function applyCors(res: NextResponse, origin: string | null): NextResponse {
  res.headers.append("Vary", "Origin");
  if (origin) {
    res.headers.set("Access-Control-Allow-Origin", origin);
    res.headers.set("Access-Control-Allow-Methods", ALLOW_METHODS);
    res.headers.set("Access-Control-Allow-Headers", ALLOW_HEADERS);
    res.headers.set("Access-Control-Max-Age", "600");
  }
  return res;
}

export function middleware(req: NextRequest) {
  const origin = allowedOrigin(req.headers.get("origin"));
  if (req.method === "OPTIONS") {
    // Preflight: origin yang tidak diizinkan tetap 204 tetapi tanpa header CORS → diblokir browser.
    return applyCors(new NextResponse(null, { status: 204 }), origin);
  }
  return applyCors(NextResponse.next(), origin);
}

export const config = {
  matcher: ["/api/:path*", "/uploads/:path*"],
  // Runtime default (edge): middleware tidak menyentuh body request. Runtime "nodejs" sempat dipakai,
  // tetapi Next meng-clone body di middleware Node dan pada upload multipart besar (~5 MB) body yang
  // sampai ke route handler kadang kosong/terpotong. CORS_ORIGINS tetap dibaca saat runtime.
};
