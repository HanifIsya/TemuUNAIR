import "dotenv/config";
import { DEMO_ACCOUNTS, runSeed } from "./lib/seed";

async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("DATABASE_URL belum diset (lihat backend/.env.example).");
  console.log("Mengisi data demo (seluruh data lama dihapus)…");
  await runSeed(url, { log: console.log });
  console.log("Akun demo:");
  for (const [name, acc] of Object.entries(DEMO_ACCOUNTS)) {
    console.log(`  ${name.padEnd(11)} ${acc.nimNip}  /  ${acc.password}`);
  }
}

main().catch((err) => {
  console.error(err instanceof Error ? err.message : err);
  process.exit(1);
});
