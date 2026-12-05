import bcrypt from "bcryptjs";

const COST = 10;

export function hashPassword(plain: string): Promise<string> {
  return bcrypt.hash(plain, COST);
}

export function verifyPassword(plain: string, hash: string): Promise<boolean> {
  return bcrypt.compare(plain, hash);
}

let dummyHash: Promise<string> | null = null;

/**
 * Dipakai saat NIM/NIP tidak ditemukan: tetap menjalankan bcrypt.compare terhadap hash sungguhan
 * supaya waktu respons login gagal kurang lebih sama (mengurangi enumerasi akun lewat timing).
 */
export async function burnPasswordCheck(plain: string): Promise<false> {
  dummyHash ??= bcrypt.hash("temuunair-dummy-password", COST);
  await bcrypt.compare(plain, await dummyHash);
  return false;
}
