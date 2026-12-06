import { describe, expect, it } from "vitest";
import { EnvSchema } from "../../src/lib/env";

const base = { DATABASE_URL: "postgres://unused", JWT_SECRET: "x".repeat(32) };

describe("konfigurasi AI", () => {
  it("storage VPS tidak boleh aktif tanpa URL dan token layanan", () => {
    expect(EnvSchema.safeParse({ ...base, STORAGE_DRIVER: "vps" }).success).toBe(false);
    expect(EnvSchema.safeParse({ ...base, STORAGE_DRIVER: "vps", AI_SERVICE_URL: "https://vps.example.edu", AI_SERVICE_TOKEN: "x".repeat(32) }).success).toBe(true);
  });
  it("opsional hanya bila dinonaktifkan secara eksplisit di deployment", () => {
    expect(EnvSchema.safeParse(base).success).toBe(true);
    expect(EnvSchema.safeParse({ ...base, AI_REQUIRED: "true" }).success).toBe(false);
  });

  it.each(["", "short", " "])("AI aktif menolak token pendek: %s", (AI_SERVICE_TOKEN) => {
    expect(EnvSchema.safeParse({ ...base, AI_SERVICE_URL: "https://ai.example.edu", AI_SERVICE_TOKEN }).success).toBe(false);
  });

  it.each(["invalid", "file:///etc/passwd", "https://user:pass@ai.example.edu", "https://ai.example.edu?token=x", "https://ai.example.edu#x"])("menolak URL layanan tidak valid: %s", (AI_SERVICE_URL) => {
    expect(EnvSchema.safeParse({ ...base, AI_SERVICE_URL, AI_SERVICE_TOKEN: "x".repeat(32) }).success).toBe(false);
  });

  it.each(["http://127.0.0.1:8000", "https://ai.example.edu", "http://ai-private:8000"])("mengizinkan layanan valid: %s", (AI_SERVICE_URL) => {
    expect(EnvSchema.safeParse({ ...base, AI_REQUIRED: "true", AI_SERVICE_URL, AI_SERVICE_TOKEN: "x".repeat(32) }).success).toBe(true);
  });
});
