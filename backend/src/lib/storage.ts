import { mkdir, readFile, unlink, writeFile } from "node:fs/promises";
import path from "node:path";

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

let driver: StorageDriver | null = null;

/** Driver aktif. Saat ini selalu lokal di STORAGE_DIR (default backend/storage/uploads). */
export function storage(): StorageDriver {
  driver ??= new LocalStorageDriver(process.env.STORAGE_DIR || path.resolve(process.cwd(), "storage/uploads"));
  return driver;
}
