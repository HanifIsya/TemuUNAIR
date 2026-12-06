import { z } from "zod";
import { aiAutofill, aiConfigured, aiUnavailableReason, AI_UNCERTAIN } from "@/lib/ai";
import { requireUser } from "@/lib/auth";
import { query } from "@/lib/db";
import { notFound, ok, parseJson, route, unprocessable } from "@/lib/http";
import { colorCodeFromText } from "@/lib/matching/lexical";
import { COLORS } from "@/lib/status";
import { canAccessUpload, fileUrl, findUploadById } from "@/lib/uploads";

const AutofillSchema = z.object({ uploadId: z.number().int().positive() }).strict();
const UNAVAILABLE = { available: false, suggestions: null };

/**
 * POST /api/ai/autofill — saran nama/kategori/warna dari foto barang (README §5.4.C).
 * Hasil hanya saran yang bisa dikoreksi pengguna; tidak wajib untuk membuat laporan.
 * AI_SERVICE_URL kosong / layanan gagal / timeout 15 detik → { available:false } (tidak pernah berpura-pura).
 */
export const POST = route(async (req) => {
  const user = await requireUser(req);
  const { uploadId } = await parseJson(req, AutofillSchema);
  const upload = await findUploadById(uploadId);
  if (!upload || !(await canAccessUpload(user, upload))) throw notFound("Berkas tidak ditemukan.");
  if (upload.visibility !== "public") throw unprocessable("Auto-fill hanya untuk foto laporan (purpose=report).");

  if (!aiConfigured()) return ok({ ...UNAVAILABLE, ...aiUnavailableReason(false) });
  const ai = await aiAutofill(fileUrl(upload.file_key)!);
  if (!ai) return ok({ ...UNAVAILABLE, ...aiUnavailableReason(true) });
  if (!ai.name && !ai.category) return ok({ ...UNAVAILABLE, ...AI_UNCERTAIN });

  // Petakan teks bebas dari AI ke data terkontrol (kategori aktif & kode warna).
  let categoryId: number | null = null;
  let category: string | null = null;
  if (ai.category) {
    const cats = await query<{ id: string; name: string; slug: string }>(
      "SELECT id, name, slug FROM categories WHERE active AND (lower(name) = lower($1) OR slug = lower($1)) LIMIT 1",
      [ai.category],
    );
    if (cats[0]) {
      categoryId = Number(cats[0].id);
      category = cats[0].name;
    }
  }
  const mapped = colorCodeFromText(ai.color);
  const colorCode = (mapped ?? (ai.color ? "lainnya" : null)) as keyof typeof COLORS | null;

  return ok({
    available: true,
    suggestions: {
      name: ai.name ?? null,
      categoryId,
      category,
      colorCode,
      colorOther: colorCode === "lainnya" ? ai.color : null,
      color: colorCode && colorCode !== "lainnya" ? COLORS[colorCode] : (ai.color ?? null),
      attributes: ai.attributes,
    },
    confidence: ai.confidence ?? null,
  });
});
