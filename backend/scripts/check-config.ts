import "dotenv/config";
import { env } from "../src/lib/env";

try {
  const config = env();
  console.log(`Konfigurasi valid. Storage: ${config.STORAGE_DRIVER}. AI ${config.AI_SERVICE_URL ? "aktif (cek koneksi dengan npm run ai:check)" : "dinonaktifkan"}.`);
} catch (error) {
  console.error(error instanceof Error ? error.message : "Konfigurasi tidak valid.");
  process.exitCode = 1;
}
