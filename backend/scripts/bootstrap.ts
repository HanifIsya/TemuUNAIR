import "dotenv/config";
import { Client } from "pg";
import { runMigrations } from "./lib/migrate";
import { copySeedImages, runSeed } from "./lib/seed";

/**
 * Bootstrap deploy (Render): migrasi idempoten + seed HANYA bila database kosong.
 * Jangan pernah men-truncate database yang sudah dipakai; seed demo hanya untuk boot pertama.
 * Gambar demo tetap disalin ulang setiap boot karena filesystem Render ephemeral.
 */
async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("DATABASE_URL belum diset.");

  const { applied } = await runMigrations(url, console.log);
  console.log(`Migrasi: ${applied.length} diterapkan.`);

  const storageDir = process.env.STORAGE_DIR || undefined;
  await copySeedImages({ storageDir });
  console.log("Gambar demo disalin ke storage.");

  const client = new Client({ connectionString: url });
  await client.connect();
  try {
    const { rows } = await client.query<{ count: number }>("SELECT count(*)::int AS count FROM users");
    if ((rows[0]?.count ?? 0) === 0) {
      console.log("Database kosong — mengisi data demo…");
      await runSeed(url, { storageDir, log: console.log });
      console.log("Data demo selesai.");
    } else {
      console.log("Database sudah berisi — seed dilewati.");
    }
  } finally {
    await client.end();
  }
}

main().catch((err) => {
  console.error(err instanceof Error ? err.message : err);
  process.exit(1);
});
