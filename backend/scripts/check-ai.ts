import "dotenv/config";
import { aiConfigured, aiEmbed } from "../src/lib/ai";
import { env } from "../src/lib/env";
import { randomBytes } from "node:crypto";
import { VpsStorageDriver } from "../src/lib/storage";

async function main() {
  if (!aiConfigured()) throw new Error("Layanan AI belum dikonfigurasi.");
  const response = await fetch(`${env().AI_SERVICE_URL.replace(/\/+$/, "")}/health`, {
    signal: AbortSignal.timeout(5_000), redirect: "error", cache: "no-store",
  });
  if (!response.ok || (await response.json()).ready !== true) throw new Error("Health/readiness AI gagal.");
  const embedding = await aiEmbed({ text: "Pemeriksaan kesiapan layanan TemuUNAIR" });
  if (embedding?.textEmbedding?.length !== 384) throw new Error("Autentikasi atau smoke test embedding AI gagal.");
  if (env().STORAGE_DRIVER === "vps") {
    const storage = new VpsStorageDriver(env().AI_SERVICE_URL, env().AI_SERVICE_TOKEN);
    const key = `${randomBytes(16).toString("hex")}.png`;
    const bytes = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==", "base64");
    await storage.put(key, bytes);
    try {
      if (!(await storage.get(key))?.equals(bytes)) throw new Error("Storage roundtrip gagal.");
    } finally {
      await storage.delete(key);
    }
    console.log("Penyimpanan VPS siap: put/get/delete terverifikasi.");
  }
  console.log("AI siap: health, token, dan embedding teks 384-dim terverifikasi. Uji foto tetap wajib sebelum rilis.");
}

main().catch(() => {
  console.error("Pemeriksaan AI gagal. Periksa URL/token, kesiapan model, RAM, dan log layanan AI (jangan cetak token).");
  process.exitCode = 1;
});
