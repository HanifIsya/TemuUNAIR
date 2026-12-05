import { randomBytes } from "node:crypto";
import { env } from "./env";
import { query, queryOne, type Queryable } from "./db";
import type { UserRow } from "./users";

export const MAX_UPLOAD_BYTES = 5 * 1024 * 1024;

export const UPLOAD_PURPOSES = ["report", "claim_proof", "chat", "avatar"] as const;
export type UploadPurpose = (typeof UPLOAD_PURPOSES)[number];

/** Visibilitas ditentukan server dari purpose, tidak pernah dari klien. */
export function visibilityFor(purpose: UploadPurpose): "public" | "private" {
  return purpose === "report" || purpose === "avatar" ? "public" : "private";
}

export interface DetectedImage {
  mime: "image/jpeg" | "image/png" | "image/webp";
  ext: "jpg" | "png" | "webp";
}

/** Deteksi tipe dari magic bytes (bukan dari nama/ekstensi/Content-Type kiriman klien). */
export function detectImage(buf: Uint8Array): DetectedImage | null {
  if (buf.length >= 3 && buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff) return { mime: "image/jpeg", ext: "jpg" };
  const png = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  if (buf.length >= 8 && png.every((b, i) => buf[i] === b)) return { mime: "image/png", ext: "png" };
  const ascii = (from: number, to: number) => String.fromCharCode(...buf.subarray(from, to));
  if (buf.length >= 12 && ascii(0, 4) === "RIFF" && ascii(8, 12) === "WEBP") return { mime: "image/webp", ext: "webp" };
  return null;
}

export function newFileKey(ext: DetectedImage["ext"]): string {
  return `${randomBytes(16).toString("hex")}.${ext}`;
}

export function fileUrl(fileKey: string | null | undefined): string | null {
  if (!fileKey) return null;
  return `${env().APP_URL.replace(/\/+$/, "")}/uploads/${fileKey}`;
}

export interface UploadRow {
  id: string;
  file_key: string;
  owner_id: string;
  purpose: UploadPurpose;
  visibility: "public" | "private";
  mime: string;
  size_bytes: number;
}

export function findUploadByKey(key: string): Promise<UploadRow | null> {
  return queryOne<UploadRow>("SELECT * FROM uploads WHERE file_key = $1", [key]);
}

export function findUploadById(id: string | number, client?: Queryable): Promise<UploadRow | null> {
  return queryOne<UploadRow>("SELECT * FROM uploads WHERE id = $1", [id], client);
}

/**
 * Siapa yang boleh mengakses berkas private: pengunggah, admin, pihak klaim (bukti klaim),
 * dan peserta percakapan (lampiran chat).
 */
export async function canAccessUpload(user: UserRow | null, upload: UploadRow): Promise<boolean> {
  if (upload.visibility === "public") return true;
  if (!user) return false;
  if (upload.owner_id === user.id || user.role === "admin") return true;
  if (upload.purpose === "claim_proof") {
    const rows = await query(
      `SELECT 1 FROM claims WHERE $1 = ANY(proof_upload_ids) AND (claimant_id = $2 OR holder_id = $2) LIMIT 1`,
      [upload.id, user.id],
    );
    return rows.length > 0;
  }
  if (upload.purpose === "chat") {
    const rows = await query(
      `SELECT 1 FROM messages m JOIN conversations c ON c.id = m.conversation_id
        WHERE m.upload_id = $1 AND (c.claimant_id = $2 OR c.holder_id = $2) LIMIT 1`,
      [upload.id, user.id],
    );
    return rows.length > 0;
  }
  return false;
}
