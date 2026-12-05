import "dotenv/config";
import { Client } from "pg";
import { MATCHING_LOCK_KEY, recomputeAllMatches } from "../src/lib/matching/engine";

/**
 * npm run matches:recompute — hitung ulang semua match memakai match_config saat ini.
 * Default TIDAK mengirim notifikasi (pasangan yang memenuhi syarat ditandai sudah dinotifikasi);
 * tambahkan `--notify` untuk mengirim notifikasi pasangan baru.
 */
async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("DATABASE_URL belum diset (lihat backend/.env.example).");
  const notify = process.argv.includes("--notify");
  const client = new Client({ connectionString: url });
  await client.connect();
  try {
    await client.query("BEGIN");
    await client.query("SELECT pg_advisory_xact_lock($1)", [MATCHING_LOCK_KEY]);
    const r = await recomputeAllMatches(client, { notify });
    await client.query("COMMIT");
    console.log(
      `Selesai: ${r.reports} laporan hilang diproses, ${r.matches} match aktif, ` +
        `${r.statusChanges} perubahan status, ${notify ? `${r.notified} notifikasi dikirim` : "tanpa notifikasi"}.`,
    );
  } catch (err) {
    await client.query("ROLLBACK").catch(() => {});
    throw err;
  } finally {
    await client.end();
  }
}

main().catch((err) => {
  console.error(err instanceof Error ? err.message : err);
  process.exit(1);
});
