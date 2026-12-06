import { z } from "zod";
import { env } from "./env";

/**
 * AiService — klien layanan AI terpisah (FastAPI; kontrak di docs/api-contract.md §10).
 * Autofill diberi 15 detik; embedding tetap 5 detik agar tidak menahan
 * pembuatan/perubahan laporan. Kegagalan tidak pernah dilempar:
 * kegagalan / timeout / respons tidak valid → null, sehingga pemanggil memakai fallback
 * (autofill available:false, matching leksikal tanpa visual).
 */
export const AI_TIMEOUT_MS = 15_000;
export const AI_EMBED_TIMEOUT_MS = 5_000;

const AutofillResponse = z.object({
  name: z.string().trim().min(1).max(120).nullable().optional(),
  category: z.string().trim().max(60).nullable().optional(),
  color: z.string().trim().max(40).nullable().optional(),
  attributes: z.array(z.string().max(60)).max(20).optional().default([]),
  /** Deskripsi hasil analisis CLIP (bila layanan menyediakannya). */
  description: z.string().trim().max(500).nullable().optional(),
  confidence: z.number().min(0).max(1).nullable().optional(),
});
export type AiAutofill = z.infer<typeof AutofillResponse>;

const Embedding = z.array(z.number().finite()).min(8).max(4096);
const EmbedResponse = z.object({
  textEmbedding: Embedding.nullable().optional(),
  imageEmbedding: Embedding.nullable().optional(),
  model: z.string().max(100),
});
export type AiEmbedding = z.infer<typeof EmbedResponse>;

export function aiConfigured(): boolean {
  return env().AI_SERVICE_URL.length > 0 && env().AI_SERVICE_TOKEN.length >= 32;
}

export function aiUnavailableReason(configured: boolean) {
  return {
    reason: configured ? "unavailable" : "disabled",
    message: configured
      ? "Layanan AI sedang tidak tersedia. Coba pencarian kata kunci atau lengkapi detail manual."
      : "Layanan AI belum diaktifkan. Coba pencarian kata kunci atau lengkapi detail manual.",
  };
}

export const AI_UNCERTAIN = {
  reason: "uncertain",
  message: "Barang pada foto belum dikenali dengan yakin. Coba foto lebih jelas atau isi kata kunci manual.",
};

async function post<S extends z.ZodType>(
  path: string,
  body: unknown,
  schema: S,
  timeoutMs = AI_TIMEOUT_MS,
): Promise<z.infer<S> | null> {
  if (!aiConfigured()) return null;
  const base = env().AI_SERVICE_URL.replace(/\/+$/, "");
  const headers: Record<string, string> = { "Content-Type": "application/json" };
  if (env().AI_SERVICE_TOKEN) headers.Authorization = `Bearer ${env().AI_SERVICE_TOKEN}`;
  const startedAt = Date.now();
  let outcome = "error";
  try {
    const res = await fetch(`${base}${path}`, {
      method: "POST",
      headers,
      body: JSON.stringify(body),
      redirect: "error",
      cache: "no-store",
      signal: AbortSignal.timeout(timeoutMs),
    });
    if (!res.ok) {
      outcome = `http_${res.status}`;
      console.warn(`[ai] ${path} → HTTP ${res.status}`);
      return null;
    }
    const parsed = schema.safeParse(await res.json());
    if (!parsed.success) {
      outcome = "invalid_response";
      console.warn(`[ai] ${path} → respons tidak sesuai kontrak`);
      return null;
    }
    outcome = "ok";
    return parsed.data;
  } catch (err) {
    outcome = (err as Error).name === "TimeoutError" ? "timeout" : "network_or_response_error";
    console.warn(`[ai] ${path} gagal: ${(err as Error).name === "TimeoutError" ? "timeout" : "network_or_response_error"}`);
    return null;
  } finally {
    // Tidak mencatat token, URL foto, atau deskripsi pengguna.
    console.info(JSON.stringify({ event: "ai_request", path, outcome, durationMs: Date.now() - startedAt }));
  }
}

/** POST {AI_SERVICE_URL}/autofill — saran nama/kategori/warna dari foto barang. */
export function aiAutofill(imageUrl: string): Promise<AiAutofill | null> {
  return post("/autofill", { imageUrl }, AutofillResponse);
}

/**
 * Deskripsi siap-cari dari hasil YOLO (objek) + CLIP (atribut visual).
 * Memakai `description` yang diberikan layanan bila ada; jika tidak, susun dari
 * nama + warna + atribut (mis. "Dompet, warna hitam, kulit, zipper").
 */
export function composeDescription(ai: AiAutofill): string {
  if (ai.description) return ai.description;
  const parts: string[] = [];
  if (ai.name) parts.push(ai.name);
  if (ai.color) parts.push(`warna ${ai.color}`);
  parts.push(...(ai.attributes ?? []));
  return parts.join(", ").trim();
}

/** POST {AI_SERVICE_URL}/embed — embedding teks (nama + deskripsi) dan/atau gambar. */
export function aiEmbed(input: { text?: string | null; imageUrl?: string | null }): Promise<AiEmbedding | null> {
  if (!input.text && !input.imageUrl) return Promise.resolve(null);
  return post(
    "/embed",
    { text: input.text ?? null, imageUrl: input.imageUrl ?? null },
    EmbedResponse,
    AI_EMBED_TIMEOUT_MS,
  );
}
