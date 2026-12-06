import "dotenv/config";
import { spawn, type ChildProcess } from "node:child_process";
import { existsSync, rmSync } from "node:fs";
import path from "node:path";
import type { TestProject } from "vitest/node";
import { ensureDatabase, runMigrations } from "../../scripts/lib/migrate";
import { runSeed } from "../../scripts/lib/seed";

export const TEST_CORS_ORIGIN = "http://localhost:5000";
const TEST_PORT = Number(process.env.TEST_PORT ?? 3999);

declare module "vitest" {
  export interface ProvidedContext {
    baseUrl: string;
    jwtSecret: string;
    dbUrl: string;
  }
}

function testDatabaseUrl(): string {
  if (process.env.TEST_DATABASE_URL) return process.env.TEST_DATABASE_URL;
  const base = process.env.DATABASE_URL;
  if (!base) throw new Error("DATABASE_URL belum diset (lihat backend/.env.example).");
  const url = new URL(base);
  url.pathname = `/${url.pathname.replace(/^\//, "")}_test`;
  return url.toString();
}

async function waitForHealth(baseUrl: string, child: ChildProcess | null, timeoutMs = 60_000): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  let lastError = "";
  while (Date.now() < deadline) {
    if (child && child.exitCode !== null) throw new Error(`Server uji berhenti (exit ${child.exitCode}).`);
    try {
      const res = await fetch(`${baseUrl}/api/health`);
      if (res.ok) return;
      lastError = `HTTP ${res.status}`;
    } catch (err) {
      lastError = (err as Error).message;
    }
    await new Promise((r) => setTimeout(r, 500));
  }
  throw new Error(`Server uji tidak siap dalam ${timeoutMs / 1000} detik: ${lastError}`);
}

/**
 * 1. Siapkan database uji (buat bila belum ada) → migrasi → seed ulang.
 * 2. Jalankan `next start` di port uji dengan DATABASE_URL uji (butuh `npm run build` lebih dulu),
 *    kecuali TEST_BASE_URL diset (server sudah berjalan dan memakai database uji yang sama).
 */
export default async function setup(project: TestProject) {
  const jwtSecret = process.env.JWT_SECRET;
  if (!jwtSecret) throw new Error("JWT_SECRET belum diset.");

  const dbUrl = testDatabaseUrl();
  // Berkas uji dipisah dari storage pengembangan dan dibersihkan setiap run.
  const storageDir = path.resolve("storage/test-uploads");
  rmSync(storageDir, { recursive: true, force: true });
  await ensureDatabase(dbUrl);
  await runMigrations(dbUrl);
  await runSeed(dbUrl, { storageDir });

  let baseUrl = process.env.TEST_BASE_URL?.replace(/\/+$/, "");
  let child: ChildProcess | null = null;

  if (!baseUrl) {
    if (!existsSync(path.resolve(".next/BUILD_ID"))) {
      throw new Error("Build belum ada. Jalankan `npm run build` sebelum `npm run test:api`.");
    }
    baseUrl = `http://localhost:${TEST_PORT}`;
    const nextBin = path.resolve("node_modules/next/dist/bin/next");
    child = spawn(process.execPath, [nextBin, "start", "-p", String(TEST_PORT)], {
      env: {
        ...process.env,
        NODE_ENV: "production",
        DATABASE_URL: dbUrl,
        CORS_ORIGINS: TEST_CORS_ORIGIN,
        STORAGE_DIR: storageDir,
        STORAGE_DRIVER: "local",
        AI_REQUIRED: "false",
        AI_SERVICE_URL: "",
        AI_SERVICE_TOKEN: "",
      },
      stdio: ["ignore", "pipe", "pipe"],
    });
    child.stderr?.on("data", (d: Buffer) => process.stderr.write(`[server] ${d}`));
  }

  try {
    await waitForHealth(baseUrl, child);
  } catch (err) {
    child?.kill();
    throw err;
  }

  project.provide("baseUrl", baseUrl);
  project.provide("jwtSecret", jwtSecret);
  project.provide("dbUrl", dbUrl);

  return async () => {
    child?.kill();
  };
}
