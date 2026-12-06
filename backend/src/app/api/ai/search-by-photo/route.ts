import { z } from "zod";
import { aiAutofill, aiConfigured, aiUnavailableReason, AI_UNCERTAIN, composeDescription } from "@/lib/ai";
import { requireUser } from "@/lib/auth";
import { notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { searchReports } from "@/lib/matching/search";
import { colorCodeFromText, tokenize } from "@/lib/matching/lexical";
import { PaginationSchema } from "@/lib/pagination";
import { canAccessUpload, fileUrl, findUploadById } from "@/lib/uploads";

const Schema = PaginationSchema.extend({
  uploadId: z.number().int().positive(),
  /** Jenis laporan yang dicari; default "found" (pencari mencari barang yang ditemukan). */
  type: z.enum(["lost", "found"]).default("found"),
});

const UNAVAILABLE = { available: false, description: null, attributes: [], confidence: null, results: null };

/**
 * POST /api/ai/search-by-photo — cari barang lewat foto referensi (metode ML #2).
 * Alur: foto → layanan AI (YOLO memcrop objek + CLIP mendeteksi isi) → deskripsi →
 * pencarian deskripsi yang sama dengan metode #1. Hasil hanya rekomendasi.
 * AI_SERVICE_URL kosong / layanan gagal / timeout → 200 { available:false } (tidak pernah berpura-pura).
 */
export const POST = route(async (req) => {
  const user = await requireUser(req);
  const body = await parseJson(req, Schema);
  const upload = await findUploadById(body.uploadId);
  if (!upload || !(await canAccessUpload(user, upload))) throw notFound("Berkas tidak ditemukan.");
  if (upload.visibility !== "public") throw unprocessable("Foto referensi harus berupa foto laporan (purpose=report).");

  if (!aiConfigured()) return ok({ ...UNAVAILABLE, ...aiUnavailableReason(false) });
  const ai = await aiAutofill(fileUrl(upload.file_key)!);
  if (!ai) return ok({ ...UNAVAILABLE, ...aiUnavailableReason(true) });
  const description = composeDescription(ai);
  if (!description || !tokenize(description).some((t) => colorCodeFromText(t) === null)) {
    return ok({ ...UNAVAILABLE, ...AI_UNCERTAIN });
  }

  const results = await searchReports(user, { q: description, type: body.type, page: body.page, limit: body.limit });
  return ok({
    available: true,
    description,
    attributes: ai.attributes ?? [],
    confidence: ai.confidence ?? null,
    results,
  });
});
