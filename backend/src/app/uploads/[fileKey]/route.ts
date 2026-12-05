import { NextResponse } from "next/server";
import { optionalUser } from "@/lib/auth";
import { errorResponse, route } from "@/lib/http";
import { FILE_KEY_RE, storage } from "@/lib/storage";
import { canAccessUpload, findUploadByKey } from "@/lib/uploads";

const NOT_FOUND = () => errorResponse(404, "Berkas tidak ditemukan.");

/**
 * GET /uploads/{fileKey} — menyajikan berkas dari StorageDriver.
 * public → tanpa auth; private → Bearer + hak akses. Selain itu 404 (keberadaan berkas tidak dibocorkan).
 */
export const GET = route<{ fileKey: string }>(async (req, { params }) => {
  const { fileKey } = await params;
  if (!FILE_KEY_RE.test(fileKey)) return NOT_FOUND(); // menolak '..', '/', '%2f', dsb.

  const upload = await findUploadByKey(fileKey);
  if (!upload) return NOT_FOUND();
  if (upload.visibility === "private") {
    const user = await optionalUser(req);
    if (!(await canAccessUpload(user, upload))) return NOT_FOUND();
  }

  const data = await storage().get(fileKey);
  if (!data) return NOT_FOUND();

  return new NextResponse(new Uint8Array(data), {
    status: 200,
    headers: {
      "Content-Type": upload.mime,
      "Content-Length": String(data.length),
      "Cache-Control": upload.visibility === "public" ? "public, max-age=86400, immutable" : "private, no-store",
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "default-src 'none'",
    },
  });
});
