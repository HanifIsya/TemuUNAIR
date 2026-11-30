import { z } from "zod";
import { requireUser } from "@/lib/auth";
import { notFound, ok, parseJson, route } from "@/lib/http";
import { canAccessUpload, findUploadById } from "@/lib/uploads";

const AutofillSchema = z.object({ uploadId: z.number().int().positive() }).strict();

/**
 * POST /api/ai/autofill — saran nama/kategori/warna dari foto.
 * Layanan AI (YOLO/CLIP) belum tersedia: selalu { available: false } dan tidak pernah berpura-pura.
 * Integrasi AI_SERVICE_URL dikerjakan di Prompt 3.
 */
export const POST = route(async (req) => {
  const user = await requireUser(req);
  const { uploadId } = await parseJson(req, AutofillSchema);
  const upload = await findUploadById(uploadId);
  if (!upload || !(await canAccessUpload(user, upload))) throw notFound("Berkas tidak ditemukan.");

  // Sampai AiService diimplementasikan (Prompt 3), jawabannya sama walaupun AI_SERVICE_URL terisi.
  return ok({ available: false, suggestions: null });
});
