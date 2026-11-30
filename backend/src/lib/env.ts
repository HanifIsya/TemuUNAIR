import { z } from "zod";

const EnvSchema = z.object({
  DATABASE_URL: z.string().min(1, "DATABASE_URL wajib diisi"),
  JWT_SECRET: z.string().min(32, "JWT_SECRET minimal 32 karakter"),
  CORS_ORIGINS: z.string().default(""),
  APP_URL: z.string().default("http://localhost:3000"),
  AI_SERVICE_URL: z.string().default(""),
  AI_SERVICE_TOKEN: z.string().default(""),
});

export type Env = z.infer<typeof EnvSchema> & { corsOrigins: string[] };

let cached: Env | null = null;

/** Dibaca saat pertama dipakai (bukan saat import) supaya `next build` tidak butuh .env. */
export function env(): Env {
  if (cached) return cached;
  const parsed = EnvSchema.safeParse(process.env);
  if (!parsed.success) {
    const msg = parsed.error.issues.map((i) => `${i.path.join(".")}: ${i.message}`).join("; ");
    throw new Error(`Konfigurasi environment tidak valid — ${msg}`);
  }
  cached = {
    ...parsed.data,
    corsOrigins: parseOrigins(parsed.data.CORS_ORIGINS),
  };
  return cached;
}

export function parseOrigins(value: string): string[] {
  return value
    .split(",")
    .map((s) => s.trim().replace(/\/+$/, ""))
    .filter(Boolean);
}
