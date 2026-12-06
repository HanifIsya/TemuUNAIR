import { z } from "zod";

export const EnvSchema = z.object({
  DATABASE_URL: z.string().min(1, "DATABASE_URL wajib diisi"),
  JWT_SECRET: z.string().min(32, "JWT_SECRET minimal 32 karakter"),
  CORS_ORIGINS: z.string().default(""),
  APP_URL: z.string().default("http://localhost:3000"),
  AI_REQUIRED: z.enum(["true", "false"]).default("false"),
  AI_SERVICE_URL: z.string().trim().default("").refine((value) => {
    if (!value) return true;
    try {
      const url = new URL(value);
      return ["https:", "http:"].includes(url.protocol) && !url.username && !url.password && !url.search && !url.hash;
    } catch {
      return false;
    }
  }, "AI_SERVICE_URL harus URL HTTP(S) tanpa kredensial, query, atau fragment"),
  AI_SERVICE_TOKEN: z.string().trim().default(""),
  STORAGE_DRIVER: z.enum(["local", "vps"]).default("local"),
}).superRefine((value, ctx) => {
  if ((value.AI_REQUIRED === "true" || value.STORAGE_DRIVER === "vps") && !value.AI_SERVICE_URL) {
    ctx.addIssue({ code: "custom", path: ["AI_SERVICE_URL"], message: "wajib diisi bila AI_REQUIRED=true atau STORAGE_DRIVER=vps" });
  }
  if (value.AI_SERVICE_URL && value.AI_SERVICE_TOKEN.length < 32) {
    ctx.addIssue({ code: "custom", path: ["AI_SERVICE_TOKEN"], message: "minimal 32 karakter bila AI aktif" });
  }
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
