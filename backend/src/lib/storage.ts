import { mkdir, readFile, unlink, writeFile } from "node:fs/promises";
import path from "node:path";
import { env } from "./env";
import { HttpError } from "./http";

/** Kunci berkas: hex acak + ekstensi gambar. Satu-satunya bentuk yang boleh menyentuh filesystem. */
export const FILE_KEY_RE = /^[a-f0-9]{16,64}\.(jpg|png|webp)$/;

/** Abstraksi penyimpanan berkas supaya driver lokal bisa diganti Supabase Storage/S3. */
export interface StorageDriver {
  put(key: string, data: Uint8Array): Promise<void>;
  /** null bila berkas tidak ada. */
  get(key: string): Promise<Buffer | null>;
  delete(key: string): Promise<void>;
}

function assertKey(key: string): void {
  if (!FILE_KEY_RE.test(key)) throw new Error(`File key tidak valid: ${key}`);
}

export class LocalStorageDriver implements StorageDriver {
  constructor(private readonly dir: string) {}

  private resolve(key: string): string {
    assertKey(key);
    const full = path.resolve(this.dir, key);
    // Pertahanan kedua terhadap path traversal (regex sudah menolak '/', '\\', '..').
    if (path.dirname(full) !== path.resolve(this.dir)) throw new Error("Path di luar direktori storage");
    return full;
  }

  async put(key: string, data: Uint8Array): Promise<void> {
    await mkdir(this.dir, { recursive: true });
    await writeFile(this.resolve(key), data, { flag: "wx" }); // jangan timpa berkas yang ada
  }

  async get(key: string): Promise<Buffer | null> {
    try {
      return await readFile(this.resolve(key));
    } catch (err) {
      if ((err as NodeJS.ErrnoException).code === "ENOENT") return null;
      throw err;
    }
  }

  async delete(key: string): Promise<void> {
    await unlink(this.resolve(key)).catch((err: NodeJS.ErrnoException) => {
      if (err.code !== "ENOENT") throw err;
    });
  }
}

/** VPS uses the same private service token; public/private authorization stays in /uploads. */
export class VpsStorageDriver implements StorageDriver {
  constructor(private readonly baseUrl: string, private readonly token: string) {}

  private async request(method: string, key: string, data?: Uint8Array): Promise<Response> {
    assertKey(key);
    try {
      const response = await fetch(`${this.baseUrl.replace(/\/+$/, "")}/files/${key}`, {
        method,
        headers: { Authorization: `Bearer ${this.token}`, ...(data ? { "Content-Type": "application/octet-stream" } : {}) },
        body: data ? new Uint8Array(data) : undefined,
        redirect: "error", cache: "no-store", signal: AbortSignal.timeout(15_000),
      });
      if (response.ok || response.status === 404 && method !== "PUT") return response;
    } catch {
      // Do not leak service tokens, URLs, or private file keys in errors.
    }
    throw new HttpError(503, "Penyimpanan VPS sedang tidak tersedia. Coba lagi nanti.");
  }

  async put(key: string, data: Uint8Array): Promise<void> {
    if (data.length === 0 || data.length > 5 * 1024 * 1024) throw new Error("Ukuran berkas tidak valid");
    await this.request("PUT", key, data);
  }

  async get(key: string): Promise<Buffer | null> {
    const response = await this.request("GET", key);
    if (response.status === 404) return null;
    const reader = response.body?.getReader();
    if (!reader) throw new HttpError(503, "Berkas VPS tidak dapat dibaca.");
    const chunks: Buffer[] = [];
    let size = 0;
    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        size += value.length;
        if (size > 5 * 1024 * 1024) {
          await reader.cancel();
          throw new Error("Berkas melebihi batas ukuran");
        }
        chunks.push(Buffer.from(value));
      }
    } catch {
      throw new HttpError(503, "Berkas VPS tidak dapat dibaca.");
    }
    return Buffer.concat(chunks);
  }

  async delete(key: string): Promise<void> {
    await this.request("DELETE", key);
  }
}

let driver: StorageDriver | null = null;

/** Render Free uses the existing VPS for persistence, never an ephemeral local fallback. */
export function storage(): StorageDriver {
  if (!driver) {
    driver = env().STORAGE_DRIVER === "vps"
      ? new VpsStorageDriver(env().AI_SERVICE_URL, env().AI_SERVICE_TOKEN)
      : new LocalStorageDriver(process.env.STORAGE_DIR || path.resolve(process.cwd(), "storage/uploads"));
  }
  return driver;
}
