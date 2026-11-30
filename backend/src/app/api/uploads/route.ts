import { requireUser } from "@/lib/auth";
import { queryOne } from "@/lib/db";
import { badRequest, ok, route, unprocessable } from "@/lib/http";
import { storage } from "@/lib/storage";
import {
  MAX_UPLOAD_BYTES,
  UPLOAD_PURPOSES,
  detectImage,
  fileUrl,
  newFileKey,
  visibilityFor,
  type UploadPurpose,
} from "@/lib/uploads";

const TOO_LARGE = "Ukuran berkas maksimal 5 MB.";

/**
 * POST /api/uploads — multipart: `file` (jpg/png/webp ≤ 5 MB) + `purpose`.
 * Tipe ditentukan dari magic bytes; visibilitas ditentukan server dari purpose.
 */
export const POST = route(async (req) => {
  const user = await requireUser(req);

  // Tolak lebih awal sebelum membaca body besar ke memori (overhead multipart ~ beberapa KB).
  const declared = Number(req.headers.get("content-length") ?? 0);
  if (declared > MAX_UPLOAD_BYTES + 64 * 1024) throw unprocessable(TOO_LARGE);

  let form: FormData;
  try {
    form = await req.formData();
  } catch {
    throw badRequest("Body harus multipart/form-data dengan field `file` dan `purpose`.");
  }

  const purpose = form.get("purpose");
  if (typeof purpose !== "string" || !(UPLOAD_PURPOSES as readonly string[]).includes(purpose)) {
    throw unprocessable("Data yang dikirim tidak valid.", {
      issues: [{ path: "purpose", code: "invalid_value", message: `purpose harus salah satu: ${UPLOAD_PURPOSES.join(", ")}.` }],
    });
  }
  const file = form.get("file");
  if (!(file instanceof File) || file.size === 0) {
    throw unprocessable("Data yang dikirim tidak valid.", {
      issues: [{ path: "file", code: "required", message: "Berkas gambar wajib diunggah." }],
    });
  }
  if (file.size > MAX_UPLOAD_BYTES) throw unprocessable(TOO_LARGE);

  const bytes = new Uint8Array(await file.arrayBuffer());
  const detected = detectImage(bytes);
  if (!detected) throw unprocessable("Berkas harus berupa gambar JPG, PNG, atau WebP.");

  const key = newFileKey(detected.ext);
  const visibility = visibilityFor(purpose as UploadPurpose);
  await storage().put(key, bytes);
  try {
    const row = await queryOne<{ id: string }>(
      `INSERT INTO uploads (file_key, owner_id, purpose, visibility, mime, size_bytes, original_name)
       VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id`,
      [key, user.id, purpose, visibility, detected.mime, bytes.length, file.name.slice(0, 200) || null],
    );
    return ok(
      { id: Number(row!.id), url: fileUrl(key), visibility, mime: detected.mime, sizeBytes: bytes.length },
      201,
    );
  } catch (err) {
    await storage().delete(key); // jangan tinggalkan berkas yatim
    throw err;
  }
});
