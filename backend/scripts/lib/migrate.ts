import { readdir, readFile } from "node:fs/promises";
import path from "node:path";
import { Client } from "pg";

// Skrip npm selalu dijalankan dari folder backend/.
export const MIGRATIONS_DIR = path.resolve(process.cwd(), "db/migrations");

export interface MigrateResult {
  applied: string[];
  skipped: string[];
}

/**
 * Menjalankan file SQL di db/migrations secara berurutan (nama file), masing-masing dalam transaksi.
 * Migrasi yang sudah jalan dicatat di tabel schema_migrations dan dilewati.
 * Isi migrasi yang sudah tercatat tidak boleh diubah — buat file baru.
 */
export async function runMigrations(databaseUrl: string, log: (msg: string) => void = () => {}): Promise<MigrateResult> {
  const client = new Client({ connectionString: databaseUrl });
  await client.connect();
  const result: MigrateResult = { applied: [], skipped: [] };
  try {
    await client.query(`
      CREATE TABLE IF NOT EXISTS schema_migrations (
        name       TEXT PRIMARY KEY,
        applied_at TIMESTAMPTZ NOT NULL DEFAULT now()
      )`);
    // Cegah dua proses migrasi berjalan bersamaan.
    await client.query("SELECT pg_advisory_lock(727274)");

    const files = (await readdir(MIGRATIONS_DIR)).filter((f) => f.endsWith(".sql")).sort();
    const done = new Set(
      (await client.query<{ name: string }>("SELECT name FROM schema_migrations")).rows.map((r) => r.name),
    );

    for (const file of files) {
      if (done.has(file)) {
        result.skipped.push(file);
        continue;
      }
      const sql = await readFile(path.join(MIGRATIONS_DIR, file), "utf8");
      try {
        await client.query("BEGIN");
        await client.query(sql);
        await client.query("INSERT INTO schema_migrations (name) VALUES ($1)", [file]);
        await client.query("COMMIT");
        result.applied.push(file);
        log(`  ✓ ${file}`);
      } catch (err) {
        await client.query("ROLLBACK");
        throw new Error(`Migrasi ${file} gagal: ${(err as Error).message}`);
      }
    }
  } finally {
    await client.query("SELECT pg_advisory_unlock(727274)").catch(() => {});
    await client.end();
  }
  return result;
}

/** Membuat database bila belum ada (dipakai untuk database uji). */
export async function ensureDatabase(databaseUrl: string): Promise<void> {
  const url = new URL(databaseUrl);
  const dbName = decodeURIComponent(url.pathname.replace(/^\//, ""));
  if (!/^[a-zA-Z0-9_]+$/.test(dbName)) throw new Error(`Nama database tidak valid: ${dbName}`);
  url.pathname = "/postgres";
  const client = new Client({ connectionString: url.toString() });
  await client.connect();
  try {
    const exists = await client.query("SELECT 1 FROM pg_database WHERE datname = $1", [dbName]);
    if (exists.rowCount === 0) await client.query(`CREATE DATABASE "${dbName}"`);
  } finally {
    await client.end();
  }
}
