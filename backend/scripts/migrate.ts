import "dotenv/config";
import { runMigrations } from "./lib/migrate";

async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("DATABASE_URL belum diset (lihat backend/.env.example).");
  console.log("Menjalankan migrasi…");
  const { applied, skipped } = await runMigrations(url, console.log);
  console.log(`Selesai: ${applied.length} diterapkan, ${skipped.length} sudah ada.`);
}

main().catch((err) => {
  console.error(err instanceof Error ? err.message : err);
  process.exit(1);
});
