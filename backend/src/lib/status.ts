/**
 * Kode status (disimpan di DB) → label Indonesia (dikirim sebagai `statusLabel`).
 * Sumber kebenaran: docs/backend-design.md §4. Urutan key = urutan tampilan.
 */
export const REPORT_STATUS = {
  menunggu_verifikasi: "Menunggu Verifikasi",
  aktif: "Aktif",
  menunggu_klaim: "Menunggu Klaim",
  tersimpan_lnf: "Tersimpan di Lost & Found",
  potensi_cocok: "Menemukan Potensi Kecocokan",
  proses_verifikasi: "Dalam Proses Verifikasi",
  menunggu_pertemuan: "Menunggu Pertemuan",
  terjadwal: "Terjadwal",
  selesai: "Selesai",
  ditolak: "Ditolak",
  dibatalkan: "Dibatalkan",
} as const;

export const CLAIM_STATUS = {
  kontak: "Dalam Percakapan",
  menunggu_verifikasi: "Menunggu Verifikasi",
  disetujui: "Disetujui",
  ditolak: "Ditolak",
  dibatalkan: "Dibatalkan",
  selesai: "Selesai",
} as const;

export const HANDOVER_STATUS = {
  menunggu_konfirmasi: "Menunggu Konfirmasi",
  terjadwal: "Terjadwal",
  selesai: "Selesai",
  dibatalkan: "Dibatalkan",
  kedaluwarsa: "Kedaluwarsa",
} as const;

export const INVENTORY_STATUS = {
  tersimpan: "Tersimpan",
  menunggu_pengambilan: "Menunggu Pengambilan",
  dijadwalkan_diambil: "Dijadwalkan untuk Diambil",
  sudah_diambil: "Sudah Diambil",
  selesai: "Selesai",
  tidak_aktif: "Tidak Aktif",
} as const;

export const CONVERSATION_STATUS = {
  aktif: "Aktif",
  menunggu_jadwal: "Menunggu Jadwal",
  terjadwal: "Terjadwal",
  selesai: "Selesai",
  ditutup: "Ditutup",
} as const;

export const ACCOUNT_STATUS = {
  aktif: "Aktif",
  ditangguhkan: "Ditangguhkan",
  diblokir: "Diblokir",
} as const;

export const MATCH_STATUS = {
  baru: "Baru",
  ditinjau: "Ditinjau",
  diabaikan: "Diabaikan",
} as const;

export const MATCH_BAND = {
  tinggi: "Potensi kecocokan tinggi",
  tinjau: "Perlu ditinjau",
  rendah: "Kecocokan rendah",
} as const;

export const CONDITION = {
  baik: "Baik",
  rusak_ringan: "Rusak ringan",
  rusak_berat: "Rusak berat",
} as const;

export const REPORT_SOURCE = {
  user: "Dilaporkan Pengguna",
  admin_titip: "Dititipkan Langsung ke Admin",
} as const;

export const COLORS = {
  hitam: "Hitam",
  putih: "Putih",
  abu_abu: "Abu-abu",
  silver: "Silver",
  biru: "Biru",
  navy: "Navy",
  merah: "Merah",
  hijau: "Hijau",
  kuning: "Kuning",
  cokelat: "Cokelat",
  pink: "Pink",
  ungu: "Ungu",
  oranye: "Oranye",
  lainnya: "Lainnya",
} as const;

export type ReportStatus = keyof typeof REPORT_STATUS;
export type ClaimStatus = keyof typeof CLAIM_STATUS;
export type HandoverStatus = keyof typeof HANDOVER_STATUS;
export type InventoryStatus = keyof typeof INVENTORY_STATUS;
export type ConversationStatus = keyof typeof CONVERSATION_STATUS;
export type AccountStatus = keyof typeof ACCOUNT_STATUS;
export type ColorCode = keyof typeof COLORS;
export type Condition = keyof typeof CONDITION;

/** Label untuk kode; kembalikan kode apa adanya bila tidak dikenal (tidak pernah melempar). */
export function labelOf<T extends Record<string, string>>(map: T, code: string | null | undefined): string | null {
  if (code == null) return null;
  return (map as Record<string, string>)[code] ?? code;
}

/** Status laporan yang boleh tampil di pencarian publik. */
export const PUBLIC_REPORT_STATUSES: ReportStatus[] = [
  "aktif",
  "menunggu_klaim",
  "tersimpan_lnf",
  "potensi_cocok",
  "proses_verifikasi",
  "menunggu_pertemuan",
  "terjadwal",
  "selesai",
];
