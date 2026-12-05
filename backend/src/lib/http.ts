import { NextResponse, type NextRequest } from "next/server";
import { z, ZodError, type ZodType } from "zod";

/** Error yang aman ditampilkan ke klien: status HTTP + pesan Indonesia. */
export class HttpError extends Error {
  constructor(
    public readonly status: number,
    message: string,
    public readonly details?: unknown,
  ) {
    super(message);
    this.name = "HttpError";
  }
}

export const badRequest = (msg = "Permintaan tidak valid.", details?: unknown) => new HttpError(400, msg, details);
export const unauthorized = (msg = "Silakan masuk terlebih dahulu.") => new HttpError(401, msg);
export const forbidden = (msg = "Kamu tidak memiliki akses ke sumber ini.") => new HttpError(403, msg);
export const notFound = (msg = "Data tidak ditemukan.") => new HttpError(404, msg);
export const conflict = (msg: string, details?: unknown) => new HttpError(409, msg, details);
export const unprocessable = (msg = "Data yang dikirim tidak valid.", details?: unknown) =>
  new HttpError(422, msg, details);

export function ok<T>(data: T, status = 200, headers?: HeadersInit): NextResponse {
  return NextResponse.json({ data }, { status, headers });
}

export function noContent(): NextResponse {
  return new NextResponse(null, { status: 204 });
}

export function errorResponse(status: number, error: string, details?: unknown): NextResponse {
  return NextResponse.json(details === undefined ? { error } : { error, details }, { status });
}

/** Ubah issue Zod menjadi bentuk ringkas untuk `details.issues`. */
export function zodDetails(err: ZodError) {
  return {
    issues: err.issues.map((i) => ({
      path: i.path.join("."),
      code: i.code,
      message: i.message,
    })),
  };
}

type RouteContext<P> = { params: Promise<P> };
type Handler<P> = (req: NextRequest, ctx: RouteContext<P>) => Promise<Response>;

/**
 * Pembungkus route handler: menangkap HttpError, ZodError, dan error tak terduga
 * lalu mengubahnya menjadi format `{ error, details? }` dengan status yang benar.
 */
export function route<P = Record<string, string>>(handler: Handler<P>): Handler<P> {
  return async (req, ctx) => {
    try {
      return await handler(req, ctx);
    } catch (err) {
      if (err instanceof HttpError) return errorResponse(err.status, err.message, err.details);
      if (err instanceof ZodError) return errorResponse(422, "Data yang dikirim tidak valid.", zodDetails(err));
      console.error(`[${req.method} ${req.nextUrl.pathname}]`, err);
      return errorResponse(500, "Terjadi kesalahan pada server.");
    }
  };
}

/** Membaca body JSON lalu memvalidasi dengan schema Zod. JSON rusak → 400, tidak valid → 422. */
export async function parseJson<S extends ZodType>(req: Request, schema: S): Promise<z.infer<S>> {
  let raw: unknown;
  try {
    const text = await req.text();
    raw = text.length === 0 ? {} : JSON.parse(text);
  } catch {
    throw badRequest("Body harus berupa JSON yang valid.");
  }
  const parsed = schema.safeParse(raw);
  if (!parsed.success) throw unprocessable("Data yang dikirim tidak valid.", zodDetails(parsed.error));
  return parsed.data;
}

/** Validasi query string (URLSearchParams) dengan schema Zod. */
export function parseQuery<S extends ZodType>(req: NextRequest, schema: S): z.infer<S> {
  const obj = Object.fromEntries(req.nextUrl.searchParams.entries());
  const parsed = schema.safeParse(obj);
  if (!parsed.success) throw unprocessable("Parameter query tidak valid.", zodDetails(parsed.error));
  return parsed.data;
}
