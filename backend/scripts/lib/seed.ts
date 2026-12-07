import { copyFile, mkdir, stat } from "node:fs/promises";
import path from "node:path";
import { Client } from "pg";
import { OPENING_MESSAGE, SAFETY_MESSAGE } from "../../src/lib/conversations";
import { recomputeAllMatches } from "../../src/lib/matching/engine";
import { hashPassword } from "../../src/lib/password";

/**
 * Data demo meniru lib/app/seed.dart, disesuaikan dengan aturan desain:
 * - inventory hanya untuk laporan found  → INV-082 ditautkan ke laporan temuan baru TMU-2459;
 * - percakapan hanya lahir dari klaim yang disetujui → tiap percakapan (dimas/rani/satria) punya klaim;
 * - percakapan "rani" membahas tumbler temuan Maysha (TMU-2475) yang diklaim Rani (laporan hilang TMU-2474);
 * - laporan hilang AirPods milik Maysha (TMU-2480) ditambahkan sebagai pasangan TMU-2481 (notifikasi FE "95%");
 * - skor match TIDAK ditulis manual: dihitung mesin matching (recomputeAllMatches) setelah data dimasukkan.
 * Semua waktu relatif terhadap hari ini (WIB) supaya label "Hari ini/Kemarin" di FE tetap masuk akal.
 *
 * PERINGATAN: seed MENGHAPUS seluruh data (TRUNCATE) sebelum mengisi ulang.
 */

export const DEMO_PASSWORDS = { user: "password123", admin: "admin12345" } as const;

export const DEMO_ACCOUNTS = {
  admin: { nimNip: "198806122019032001", password: DEMO_PASSWORDS.admin },
  superAdmin: { nimNip: "197905102005011002", password: DEMO_PASSWORDS.admin },
  maysha: { nimNip: "042211533001", password: DEMO_PASSWORDS.user },
  dimas: { nimNip: "152211133002", password: DEMO_PASSWORDS.user },
  rani: { nimNip: "082211633003", password: DEMO_PASSWORDS.user },
  satria: { nimNip: "032211133004", password: DEMO_PASSWORDS.user },
  rizaldi: { nimNip: "187241005", password: DEMO_PASSWORDS.user },
  mayshaAkmala: { nimNip: "187241038", password: DEMO_PASSWORDS.user },
  hanif: { nimNip: "187241045", password: DEMO_PASSWORDS.user },
  abdul: { nimNip: "187241111", password: DEMO_PASSWORDS.user },
  suspended: { nimNip: "012211133047", password: DEMO_PASSWORDS.user },
} as const;

const IMAGES = {
  earbuds: { file: "earbuds-found.png", key: "5eed0000000000000000000000000001.png" },
  tumbler: { file: "tumbler-blue.png", key: "5eed0000000000000000000000000002.png" },
  wallet: { file: "wallet-brown.png", key: "5eed0000000000000000000000000003.png" },
  backpack: { file: "backpack-navy.png", key: "5eed0000000000000000000000000004.png" },
  studentId: { file: "student-id.png", key: "5eed0000000000000000000000000005.png" },
} as const;
type ImageName = keyof typeof IMAGES;

export interface SeedOptions {
  /** Folder aset gambar FE (default: ../assets/images dari folder backend). */
  assetsDir?: string;
  /** Folder penyimpanan unggahan (default: storage/uploads). */
  storageDir?: string;
  log?: (msg: string) => void;
}

// ---------------------------------------------------------------------------
// Utilitas waktu WIB (UTC+7, tanpa DST)
// ---------------------------------------------------------------------------
const WIB_OFFSET_MS = 7 * 60 * 60 * 1000;

function wibToday(): { y: number; m: number; d: number } {
  const now = new Date(Date.now() + WIB_OFFSET_MS);
  return { y: now.getUTCFullYear(), m: now.getUTCMonth(), d: now.getUTCDate() };
}

/** Tanggal WIB (offset hari dari hari ini) sebagai 'YYYY-MM-DD'. */
function wibDate(dayOffset: number): string {
  const { y, m, d } = wibToday();
  return new Date(Date.UTC(y, m, d + dayOffset)).toISOString().slice(0, 10);
}

/** Timestamp UTC untuk jam WIB tertentu pada hari (offset). */
function wibAt(dayOffset: number, hhmm: string): Date {
  const { y, m, d } = wibToday();
  const [hh, mm] = hhmm.split(":").map(Number) as [number, number];
  const at = new Date(Date.UTC(y, m, d + dayOffset, hh, mm) - WIB_OFFSET_MS);
  // Kejadian "hari ini" (atau lampau) tidak boleh jatuh di masa depan bila seed dijalankan pagi hari:
  // padatkan ke satu jam terakhir sebelum sekarang dengan urutan tetap. Jadwal ke depan (offset > 0) dibiarkan.
  if (dayOffset <= 0 && at.getTime() > Date.now() - 60_000) {
    const endOfDay = Date.UTC(y, m, d + dayOffset, 23, 59) - WIB_OFFSET_MS;
    return new Date(Date.now() - 60_000 - (endOfDay - at.getTime()) / 24);
  }
  return at;
}

// ---------------------------------------------------------------------------

/**
 * Salin gambar demo ke storage unggahan (idempoten). Dipakai seed dan bootstrap deploy:
 * filesystem Render bersifat ephemeral, jadi gambar demo disalin ulang setiap boot.
 */
export async function copySeedImages(opts: SeedOptions = {}): Promise<Record<string, number>> {
  const assetsDir = opts.assetsDir ?? path.resolve(process.cwd(), "../assets/images");
  const storageDir = opts.storageDir ?? path.resolve(process.cwd(), "storage/uploads");
  await mkdir(storageDir, { recursive: true });
  const imageSizes: Record<string, number> = {};
  for (const img of Object.values(IMAGES)) {
    const src = path.join(assetsDir, img.file);
    const dest = path.join(storageDir, img.key);
    await copyFile(src, dest);
    imageSizes[img.key] = (await stat(dest)).size;
  }
  return imageSizes;
}

export async function runSeed(databaseUrl: string, opts: SeedOptions = {}): Promise<void> {
  const log = opts.log ?? (() => {});
  const storageDir = opts.storageDir ?? path.resolve(process.cwd(), "storage/uploads");

  // Salin gambar demo ke storage (idempoten).
  const imageSizes = await copySeedImages({ ...opts, storageDir });

  const [userHash, adminHash] = await Promise.all([
    hashPassword(DEMO_PASSWORDS.user),
    hashPassword(DEMO_PASSWORDS.admin),
  ]);

  const c = new Client({ connectionString: databaseUrl });
  await c.connect();
  const one = async <T = Record<string, unknown>>(sql: string, params: unknown[] = []): Promise<T> => {
    const res = await c.query(sql, params);
    return res.rows[0] as T;
  };
  const id = async (sql: string, params: unknown[] = []): Promise<string> =>
    (await one<{ id: string }>(sql, params)).id;

  try {
    await c.query("BEGIN");
    await c.query(`
      TRUNCATE admin_activity_logs, content_flags, saved_items, notifications, handovers,
               conversation_reads, messages, conversations, claims, match_config, matches,
               inventory_history, inventory_items, report_status_history, reports, uploads,
               users, categories, locations
      RESTART IDENTITY CASCADE`);

    // -- Lokasi ---------------------------------------------------------------
    const loc: Record<string, string> = {};
    const addLoc = async (
      name: string,
      kind: "kampus" | "gedung" | "titik",
      parent: string | null,
      flags: { meeting?: boolean; storage?: boolean } = {},
    ) => {
      loc[name] = await id(
        `INSERT INTO locations (name, kind, parent_id, is_meeting_point, is_storage)
         VALUES ($1, $2, $3, $4, $5) RETURNING id`,
        [name, kind, parent ? loc[parent] : null, flags.meeting ?? false, flags.storage ?? false],
      );
    };
    // Lokasi asli UNAIR — kampus, fakultas/tingkat gedung, dan titik penting.
    // Hanya lokasi yang memang ada & umum diketahui; tidak ada nama karangan.
    // Kampus B (Mulyorejo): semua fakultas & titik utama.
    // Kampus C (Dharmawangsa): FST & sekitarnya.
    // Kampus A (Kampus Dharmawangsa/Selama): area RS & sekitarnya.
    await addLoc("Kampus A", "kampus", null);
    await addLoc("Kampus B", "kampus", null);
    await addLoc("Kampus C", "kampus", null);

    // --- Kampus B ---
    await addLoc("Kantor Rektorat", "gedung", "Kampus B");
    await addLoc("Gedung Bina Pendidikan", "gedung", "Kampus B");
    await addLoc("Perpustakaan Kampus B", "gedung", "Kampus B");
    await addLoc("Perpustakaan Pusat", "gedung", "Kampus B");
    await addLoc("Fakultas Ekonomi dan Bisnis", "gedung", "Kampus B");
    await addLoc("Fakultas Ilmu Sosial dan Ilmu Politik", "gedung", "Kampus B");
    await addLoc("FISIP UNAIR", "gedung", "Kampus B");
    await addLoc("Fakultas Hukum", "gedung", "Kampus B");
    await addLoc("Fakultas Psikologi", "gedung", "Kampus B");
    await addLoc("Fakultas Vokasi", "gedung", "Kampus B");
    await addLoc("Fakultas Logika", "gedung", "Kampus B");
    await addLoc("Fakultas Ilmu Budaya", "gedung", "Kampus B");
    await addLoc("Masjid Ulul Albab", "gedung", "Kampus B");
    await addLoc("Airlangga Convention Center", "gedung", "Kampus B");
    await addLoc("Asrama Mahasiswa", "gedung", "Kampus B");
    await addLoc("Graha UNAIR", "gedung", "Kampus B");
    // --- Kampus C ---
    await addLoc("FST UNAIR", "gedung", "Kampus C");
    await addLoc("Fakultas Sains dan Teknologi", "gedung", "Kampus C");
    await addLoc("Fakultas Kesehatan Masyarakat", "gedung", "Kampus C");
    await addLoc("Fakultas Farmasi", "gedung", "Kampus C");
    await addLoc("Fakultas Kedokteran Gigi", "gedung", "Kampus C");
    await addLoc("Fakultas Kedokteran", "gedung", "Kampus C");
    await addLoc("Rumah Sakit Universitas Airlangga", "gedung", "Kampus C");
    // --- Kampus A / Dharmawangsa ---
    await addLoc("RS Dr. Soetomo", "gedung", "Kampus A");
    await addLoc("Pascasarjana UNAIR", "gedung", "Kampus A");

    // Titik penting / Lost & Found
    await addLoc("Kantor Lost & Found Kampus B", "titik", "Perpustakaan Kampus B", { meeting: true, storage: true });
    await addLoc("Lobby Perpustakaan", "titik", "Perpustakaan Kampus B", { meeting: true });
    await addLoc("Pos Satpam Kampus B", "titik", "Kampus B", { meeting: true });
    await addLoc("Pos Satpam Kampus C", "titik", "Kampus C", { meeting: true });
    await addLoc("Kantor Lost & Found FISIP", "titik", "FISIP UNAIR", { storage: true });
    await addLoc("Lobby FISIP", "titik", "FISIP UNAIR", { meeting: true });
    await addLoc("Kantor Lost & Found Kampus C", "titik", "Kampus C", { meeting: true, storage: true });
    await addLoc("Kantin Pusat UNAIR", "titik", "Kampus B", { meeting: true });
    await addLoc("Kantin FST", "titik", "FST UNAIR", { meeting: true });
    await addLoc("Parkir Kampus B", "titik", "Kampus B", { meeting: true });
    await addLoc("Parkir Kampus C", "titik", "Kampus C", { meeting: true });
    await addLoc("Lobby Gedung Bina Pendidikan", "titik", "Gedung Bina Pendidikan", { meeting: true });
    await addLoc("Lobby Fakultas Ekonomi dan Bisnis", "titik", "Fakultas Ekonomi dan Bisnis", { meeting: true });
    await addLoc("Hall Masjid Ulul Albab", "titik", "Masjid Ulul Albab", { meeting: true });

    // -- Kategori -------------------------------------------------------------
    const cat: Record<string, string> = {};
    const categories: [string, string][] = [
      ["elektronik", "Elektronik"],
      ["dokumen", "Dokumen"],
      ["aksesori", "Aksesori"],
      ["botol-minum", "Botol minum"],
      ["tas", "Tas"],
      ["dompet", "Dompet"],
      ["kunci", "Kunci"],
      ["lainnya", "Lainnya"],
    ];
    for (const [i, [slug, name]] of categories.entries()) {
      cat[slug] = await id("INSERT INTO categories (slug, name, sort_order) VALUES ($1, $2, $3) RETURNING id", [
        slug,
        name,
        i === categories.length - 1 ? 99 : i + 1,
      ]);
    }

    // -- Pengguna -------------------------------------------------------------
    const usr: Record<string, string> = {};
    const addUser = async (key: string, u: Record<string, unknown>) => {
      usr[key] = await id(
        `INSERT INTO users (nim_nip, password_hash, name, email, phone, role, is_super_admin,
                            lokasi_penugasan_id, civitas_type, faculty, study_program, position,
                            status, status_reason)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14) RETURNING id`,
        [
          u.nimNip,
          u.role === "admin" ? adminHash : userHash,
          u.name,
          u.email ?? null,
          u.phone ?? null,
          u.role ?? "user",
          u.superAdmin ?? false,
          u.lokasi ? loc[u.lokasi as string] : null,
          u.civitas ?? null,
          u.faculty ?? null,
          u.prodi ?? null,
          u.position ?? null,
          u.status ?? "aktif",
          u.statusReason ?? null,
        ],
      );
    };
    await addUser("admin", {
      nimNip: DEMO_ACCOUNTS.admin.nimNip,
      name: "Putri Rahmawati",
      email: "putri.rahmawati@staf.unair.ac.id",
      role: "admin",
      lokasi: "Kampus B",
      civitas: "tendik",
      position: "Petugas Kampus B • Perpustakaan",
    });
    await addUser("superAdmin", {
      nimNip: DEMO_ACCOUNTS.superAdmin.nimNip,
      name: "Bambang Setiawan",
      email: "bambang.setiawan@staf.unair.ac.id",
      role: "admin",
      superAdmin: true,
      lokasi: "Kampus B",
      civitas: "tendik",
      position: "Koordinator Lost & Found UNAIR",
    });
    await addUser("maysha", {
      nimNip: DEMO_ACCOUNTS.maysha.nimNip,
      name: "Maysha Putri",
      email: "maysha.putri@unair.ac.id",
      phone: "081234567890",
      civitas: "mahasiswa",
      faculty: "Fakultas Sains dan Teknologi",
      prodi: "Sistem Informasi",
    });
    await addUser("dimas", {
      nimNip: DEMO_ACCOUNTS.dimas.nimNip,
      name: "Dimas Arya Pratama",
      email: "dimas.arya@unair.ac.id",
      civitas: "mahasiswa",
      faculty: "Fakultas Vokasi",
      prodi: "Teknik Informatika",
    });
    await addUser("rani", {
      nimNip: DEMO_ACCOUNTS.rani.nimNip,
      name: "Rani Nabila Putri",
      email: "rani.nabila@unair.ac.id",
      civitas: "mahasiswa",
      faculty: "Fakultas Sains dan Teknologi",
      prodi: "Biologi",
    });
    await addUser("satria", {
      nimNip: DEMO_ACCOUNTS.satria.nimNip,
      name: "Satria Wibowo",
      email: "satria.wibowo@unair.ac.id",
      civitas: "mahasiswa",
      faculty: "Fakultas Hukum",
      prodi: "Ilmu Hukum",
    });
    await addUser("rizaldi", {
      nimNip: DEMO_ACCOUNTS.rizaldi.nimNip,
      name: "Rizaldi Rizki Saputra",
      email: "rizaldi.rizki@unair.ac.id",
      phone: "081234560001",
      civitas: "mahasiswa",
      faculty: "Fakultas Vokasi",
      prodi: "Teknik Informatika",
    });
    await addUser("mayshaAkmala", {
      nimNip: DEMO_ACCOUNTS.mayshaAkmala.nimNip,
      name: "Maysha Akmala Dina Azzahra",
      email: "maysha.akmala@unair.ac.id",
      phone: "081234560002",
      civitas: "mahasiswa",
      faculty: "Fakultas Ilmu Sosial dan Ilmu Politik",
      prodi: "Ilmu Komunikasi",
    });
    await addUser("hanif", {
      nimNip: DEMO_ACCOUNTS.hanif.nimNip,
      name: "Hanif Isya Annafi",
      email: "hanif.isya@unair.ac.id",
      phone: "081234560003",
      civitas: "mahasiswa",
      faculty: "Fakultas Vokasi",
      prodi: "Teknik Informatika",
    });
    await addUser("abdul", {
      nimNip: DEMO_ACCOUNTS.abdul.nimNip,
      name: "Abdul Hakim Fathur Rochman",
      email: "abdul.hakim@unair.ac.id",
      phone: "081234560004",
      civitas: "mahasiswa",
      faculty: "Fakultas Ekonomi dan Bisnis",
      prodi: "Manajemen",
    });
    await addUser("suspended", {
      nimNip: DEMO_ACCOUNTS.suspended.nimNip,
      name: "Andi Firmansyah",
      email: "andi.firmansyah@unair.ac.id",
      civitas: "mahasiswa",
      faculty: "Fakultas Ekonomi dan Bisnis",
      prodi: "Manajemen",
      status: "ditangguhkan",
      statusReason: "Membuat laporan palsu berulang (data demo).",
    });

    // -- Unggahan (gambar demo) ----------------------------------------------
    const img: Record<string, string> = {};
    for (const [name, meta] of Object.entries(IMAGES)) {
      img[name] = await id(
        `INSERT INTO uploads (file_key, owner_id, purpose, visibility, mime, size_bytes, original_name)
         VALUES ($1, $2, 'report', 'public', 'image/png', $3, $4) RETURNING id`,
        [meta.key, usr.admin, imageSizes[meta.key], meta.file],
      );
    }

    // -- Laporan --------------------------------------------------------------
    const rep: Record<string, string> = {};
    interface R {
      kode: string;
      type: "lost" | "found";
      source?: "user" | "admin_titip";
      reporter: string;
      createdBy?: string;
      name: string;
      category: string;
      color: string;
      location: string;
      locationText?: string;
      day: number;
      time: string;
      description: string;
      ciri: string;
      condition?: string;
      image: ImageName;
      status: string;
      depositor?: string;
      adminNotes?: string;
      verified?: boolean;
    }
    const addReport = async (r: R) => {
      const verified = r.verified ?? r.status !== "menunggu_verifikasi";
      rep[r.kode] = await id(
        `INSERT INTO reports (kode, type, source, reporter_id, created_by_id, name, category_id, color_code,
                              location_id, location_text, occurred_date, occurred_time, description,
                              ciri_khusus, condition, image_upload_id, status, admin_notes, depositor_name,
                              verified_at, verified_by_id, created_at)
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$20,$21,$22)
         RETURNING id`,
        [
          r.kode,
          r.type,
          r.source ?? "user",
          usr[r.reporter],
          usr[r.createdBy ?? r.reporter],
          r.name,
          cat[r.category],
          r.color,
          loc[r.location],
          r.locationText ?? null,
          wibDate(r.day),
          r.time,
          r.description,
          r.ciri,
          r.condition ?? null,
          img[r.image],
          r.status,
          r.adminNotes ?? null,
          r.depositor ?? null,
          verified ? new Date(Math.min(wibAt(r.day, r.time).getTime() + 2 * 3600_000, Date.now() - 30_000)) : null,
          verified ? usr.admin : null,
          wibAt(r.day, r.time),
        ],
      );
      // Riwayat status: awal → (verifikasi) → status sekarang
      const initial = r.source === "admin_titip" ? r.status : "menunggu_verifikasi";
      await c.query(
        `INSERT INTO report_status_history (report_id, from_status, to_status, changed_by_id, created_at)
         VALUES ($1, NULL, $2, $3, $4)`,
        [rep[r.kode], initial, usr[r.createdBy ?? r.reporter], wibAt(r.day, r.time)],
      );
      if (initial !== r.status) {
        await c.query(
          `INSERT INTO report_status_history (report_id, from_status, to_status, changed_by_id, created_at)
           VALUES ($1, $2, $3, NULL, $4)`,
          [rep[r.kode], initial, r.status, new Date(Math.min(wibAt(r.day, r.time).getTime() + 3 * 3600_000, Date.now() - 20_000))],
        );
      }
    };

    await addReport({
      kode: "TMU-2480",
      type: "lost",
      reporter: "maysha",
      name: "AirPods Pro",
      category: "elektronik",
      color: "putih",
      location: "Perpustakaan Kampus B",
      locationText: "Ruang baca lantai 2",
      day: 0,
      time: "08:00",
      description: "AirPods Pro putih beserta case-nya tertinggal di meja baca.",
      ciri: "Ukiran kecil huruf M di bagian bawah casing.",
      image: "earbuds",
      status: "menunggu_pertemuan",
      verified: true,
    });
    await addReport({
      kode: "TMU-2481",
      type: "found",
      reporter: "dimas",
      name: "AirPods Pro Gen 2",
      category: "elektronik",
      color: "putih",
      location: "Perpustakaan Kampus B",
      locationText: "Meja area baca lantai 2",
      day: 0,
      time: "09:40",
      description: "Ditemukan di meja area baca lantai 2. Casing dan earbuds dalam kondisi baik.",
      ciri: "Ukiran kecil huruf M di bagian bawah casing.",
      condition: "baik",
      image: "earbuds",
      status: "menunggu_pertemuan",
      verified: true,
    });
    await addReport({
      kode: "TMU-2474",
      type: "lost",
      reporter: "rani",
      name: "Tumbler Stainless Biru",
      category: "botol-minum",
      color: "biru",
      location: "FST UNAIR",
      day: -2,
      time: "14:20",
      description: "Tumbler biru navy dengan stiker kecil di bagian bawah.",
      ciri: "Stiker berbentuk awan di bagian bawah tumbler.",
      image: "tumbler",
      status: "menunggu_pertemuan",
      verified: true,
    });
    await addReport({
      kode: "TMU-2475",
      type: "found",
      reporter: "maysha",
      name: "Tumbler Stainless Biru",
      category: "botol-minum",
      color: "biru",
      location: "FST UNAIR",
      locationText: "Kantin FST",
      day: -2,
      time: "16:00",
      description: "Tumbler stainless biru tertinggal di meja kantin FST.",
      ciri: "Stiker kecil berbentuk awan di bagian bawah.",
      condition: "baik",
      image: "tumbler",
      status: "menunggu_pertemuan",
      verified: true,
    });
    await addReport({
      kode: "TMU-2466",
      type: "found",
      source: "admin_titip",
      reporter: "admin",
      name: "Dompet Kartu Cokelat",
      category: "dompet",
      color: "cokelat",
      location: "Kampus C",
      day: -3,
      time: "11:15",
      description: "Dompet kartu kecil berwarna cokelat.",
      ciri: "Berisi kartu e-money bergambar kucing.",
      condition: "baik",
      image: "wallet",
      status: "tersimpan_lnf",
      depositor: "Satpam Kampus C",
      adminNotes: "Diterima dari satpam shift pagi.",
    });
    await addReport({
      kode: "TMU-2458",
      type: "lost",
      reporter: "maysha",
      name: "Tas Ransel Navy",
      category: "tas",
      color: "navy",
      location: "Perpustakaan Pusat",
      day: -4,
      time: "16:10",
      description: "Tas ransel navy berisi buku kuliah dan alat tulis.",
      ciri: "Gantungan kunci boneka beruang di resleting depan.",
      image: "backpack",
      status: "potensi_cocok",
      verified: true,
    });
    await addReport({
      kode: "TMU-2459",
      type: "found",
      source: "admin_titip",
      reporter: "admin",
      name: "Tas Ransel Navy",
      category: "tas",
      color: "navy",
      location: "Perpustakaan Pusat",
      locationText: "Loker ruang baca",
      day: -4,
      time: "18:30",
      description: "Tas ransel navy berisi buku kuliah, ditemukan petugas saat menutup perpustakaan.",
      ciri: "Gantungan kunci boneka beruang; nama di buku catatan.",
      condition: "baik",
      image: "backpack",
      status: "potensi_cocok",
      depositor: "Petugas Perpustakaan Pusat",
    });
    await addReport({
      kode: "TMU-2449",
      type: "found",
      reporter: "satria",
      name: "Kartu Tanda Mahasiswa",
      category: "dokumen",
      color: "biru",
      location: "FISIP UNAIR",
      locationText: "Koridor lantai 1",
      day: -5,
      time: "10:20",
      description: "Kartu mahasiswa dalam holder biru ditemukan di koridor.",
      ciri: "Foto pemilik berkacamata; holder bergambar logo UNAIR.",
      condition: "baik",
      image: "studentId",
      status: "terjadwal",
      verified: true,
    });
    await addReport({
      kode: "TMU-2490",
      type: "lost",
      reporter: "dimas",
      name: "Kunci Motor dengan Gantungan Biru",
      category: "kunci",
      color: "hitam",
      location: "Fakultas Vokasi",
      locationText: "Parkiran motor",
      day: 0,
      time: "07:30",
      description: "Kunci motor Honda dengan gantungan karet biru.",
      ciri: "Gantungan bertuliskan nama 'DIMAS'.",
      image: "wallet",
      status: "menunggu_verifikasi",
    });

    // -- Inventory ------------------------------------------------------------
    const inv: Record<string, string> = {};
    const addInventory = async (
      kode: string,
      report: string,
      location: string,
      cabinet: string,
      storageCode: string,
      status: string,
      day: number,
    ) => {
      inv[kode] = await id(
        `INSERT INTO inventory_items (kode, report_id, location_id, room, cabinet, storage_code, condition,
                                      status, received_at, received_by_id)
         VALUES ($1, $2, $3, NULL, $4, $5, 'baik', $6, $7, $8) RETURNING id`,
        [kode, rep[report], loc[location], cabinet, storageCode, status, wibAt(day, "15:00"), usr.admin],
      );
      await c.query(
        `INSERT INTO inventory_history (inventory_item_id, action, after, changed_by_id, created_at)
         VALUES ($1, 'diterima', $2, $3, $4)`,
        [inv[kode], JSON.stringify({ status: "tersimpan", storage: `${location} • ${cabinet}` }), usr.admin, wibAt(day, "15:00")],
      );
    };
    await addInventory("INV-091", "TMU-2481", "Kantor Lost & Found Kampus B", "Rak B", "B-12", "menunggu_pengambilan", 0);
    await addInventory("INV-088", "TMU-2449", "Kantor Lost & Found FISIP", "Lemari A", "A-04", "dijadwalkan_diambil", -5);
    await addInventory("INV-082", "TMU-2459", "Kantor Lost & Found Kampus B", "Rak B", "B-14", "tersimpan", -4);
    await addInventory("INV-079", "TMU-2466", "Kantor Lost & Found Kampus B", "Lemari C", "C-02", "tersimpan", -3);

    // -- Matching -------------------------------------------------------------
    await c.query("INSERT INTO match_config (id, updated_by_id) VALUES (1, $1)", [usr.superAdmin]);

    // -- Klaim (semua sudah disetujui → percakapan ada) ------------------------
    const addClaim = async (
      kode: string,
      found: string,
      claimant: string,
      holder: string,
      proof: string,
      answer: string,
      day: number,
      extra: { lost?: string } = {},
    ) =>
      id(
        `INSERT INTO claims (kode, found_report_id, lost_report_id, claimant_id, holder_id, match_id, proof_text,
                             ciri_answer, status, reviewed_by_id, review_note, reviewed_at, created_at)
         VALUES ($1,$2,$3,$4,$5,NULL,$6,$7,'disetujui',$5,'Ciri cocok dengan laporan.',$8,$9) RETURNING id`,
        [
          kode,
          rep[found],
          extra.lost ? rep[extra.lost] : null,
          usr[claimant],
          usr[holder],
          proof,
          answer,
          wibAt(day, "10:20"),
          wibAt(day, "10:00"),
        ],
      );
    const claimDimas = await addClaim(
      "KLM-0001",
      "TMU-2481",
      "maysha",
      "dimas",
      "AirPods saya tertinggal di perpustakaan lantai 2 tadi pagi saat belajar.",
      "Ada ukiran kecil “M” di bagian bawah casing.",
      0,
      { lost: "TMU-2480" },
    );
    const claimRani = await addClaim(
      "KLM-0002",
      "TMU-2475",
      "rani",
      "maysha",
      "Tumbler saya hilang di area FST setelah kuliah siang.",
      "Ada stiker berbentuk awan di bagian bawah.",
      -1,
      { lost: "TMU-2474" },
    );
    const claimSatria = await addClaim(
      "KLM-0003",
      "TMU-2449",
      "maysha",
      "satria",
      "KTM saya jatuh di FISIP saat mengikuti seminar.",
      "Foto saya berkacamata dan holder-nya bergambar logo UNAIR.",
      -3,
    );
    await c.query("SELECT setval('claim_kode_seq', 3)");

    // -- Percakapan & pesan ---------------------------------------------------
    type Msg = [sender: string | null, text: string, at: Date];
    const addConversation = async (
      claim: string,
      report: string,
      claimant: string,
      holder: string,
      status: string,
      msgs: Msg[],
      maysha: { lastReadIndex: number },
    ) => {
      const convId = await id(
        `INSERT INTO conversations (claim_id, report_id, claimant_id, holder_id, status, last_message_at, created_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7) RETURNING id`,
        [claim, rep[report], usr[claimant], usr[holder], status, msgs[msgs.length - 1]![2], msgs[0]![2]],
      );
      const ids: string[] = [];
      for (const [sender, text, at] of msgs) {
        ids.push(
          await id(
            `INSERT INTO messages (conversation_id, sender_id, kind, body, created_at)
             VALUES ($1, $2, $3, $4, $5) RETURNING id`,
            [convId, sender ? usr[sender] : null, sender ? "text" : "system", text, at],
          ),
        );
      }
      const other = claimant === "maysha" ? holder : claimant;
      await c.query(
        `INSERT INTO conversation_reads (conversation_id, user_id, last_read_message_id) VALUES ($1, $2, $3), ($1, $4, $5)`,
        [convId, usr.maysha, ids[maysha.lastReadIndex], usr[other], ids[ids.length - 1]],
      );
      return convId;
    };
    // Sama dengan pesan sistem yang dibuat backend saat klaim disetujui (pembuka + panduan aman).
    const opening = OPENING_MESSAGE;
    const convDimas = await addConversation(
      claimDimas,
      "TMU-2481",
      "maysha",
      "dimas",
      "menunggu_jadwal",
      [
        [null, opening, wibAt(0, "10:20")],
        [null, SAFETY_MESSAGE, wibAt(0, "10:20")],
        ["dimas", "Halo, saya menemukan AirPods di meja baca perpustakaan. Apakah ada ciri khusus?", wibAt(0, "10:24")],
        ["maysha", "Ada ukiran kecil “M” di bagian bawah casing. Bisa dicek?", wibAt(0, "10:26")],
        ["dimas", "Ada, cocok. Kita bisa atur serah terima di Pos Satpam Kampus B.", wibAt(0, "10:28")],
      ],
      { lastReadIndex: 1 }, // 2 pesan Dimas belum dibaca
    );
    await addConversation(
      claimRani,
      "TMU-2475",
      "rani",
      "maysha",
      "aktif",
      [
        [null, opening, wibAt(-1, "14:05")],
        [null, SAFETY_MESSAGE, wibAt(-1, "14:05")],
        ["rani", "Halo, saya melihat laporan tumbler biru milikmu.", wibAt(-1, "14:10")],
        ["rani", "Saya menemukan stiker kecil di bagian bawah. Apakah itu ciri barangmu?", wibAt(-1, "14:12")],
        ["maysha", "Betul, ada stiker berbentuk awan. Terima kasih sudah menghubungi.", wibAt(-1, "14:18")],
      ],
      { lastReadIndex: 4 },
    );
    const convSatria = await addConversation(
      claimSatria,
      "TMU-2449",
      "maysha",
      "satria",
      "terjadwal",
      [
        [null, opening, wibAt(-3, "09:00")],
        [null, SAFETY_MESSAGE, wibAt(-3, "09:00")],
        ["maysha", "Apakah kartu mahasiswa masih disimpan di kantor FISIP?", wibAt(-3, "09:12")],
        ["satria", "Masih. Saya sudah menjadwalkan penyerahan di Lobby FISIP pukul 14.00.", wibAt(-3, "09:18")],
      ],
      { lastReadIndex: 2 }, // 1 pesan Satria belum dibaca
    );

    // -- Serah terima ---------------------------------------------------------
    await c.query(
      `INSERT INTO handovers (kode, claim_id, conversation_id, report_id, inventory_item_id, owner_id, holder_id,
                              proposed_by_id, scheduled_at, meeting_location_id, note, status)
       VALUES ('TRX-UNAIR-90241', $1, $2, $3, $4, $5, $6, $5, $7, $8, 'Saya memakai jaket biru.', 'menunggu_konfirmasi')`,
      [claimDimas, convDimas, rep["TMU-2481"], inv["INV-091"], usr.maysha, usr.dimas, wibAt(1, "13:00"), loc["Pos Satpam Kampus B"]],
    );
    await c.query(
      `INSERT INTO handovers (kode, claim_id, conversation_id, report_id, inventory_item_id, owner_id, holder_id,
                              proposed_by_id, scheduled_at, meeting_location_id, status)
       VALUES ('TRX-UNAIR-90242', $1, $2, $3, $4, $5, $6, $6, $7, $8, 'terjadwal')`,
      [claimSatria, convSatria, rep["TMU-2449"], inv["INV-088"], usr.maysha, usr.satria, wibAt(1, "14:00"), loc["Lobby FISIP"]],
    );

    // -- Matching: dihitung mesin, bukan angka manual -------------------------
    // notify:false → pasangan yang memenuhi syarat ditandai sudah dinotifikasi (notifikasi demo ditulis di bawah).
    const matching = await recomputeAllMatches(c, { notify: false });
    const scoreOf = async (lost: string, found: string): Promise<{ id: string; score: number } | null> => {
      const res = await c.query<{ id: string; score: number }>(
        "SELECT id, score FROM matches WHERE lost_report_id = $1 AND found_report_id = $2",
        [rep[lost], rep[found]],
      );
      return res.rows[0] ?? null;
    };
    const mAirpods = await scoreOf("TMU-2480", "TMU-2481");
    const mTumbler = await scoreOf("TMU-2474", "TMU-2475");
    const mBackpack = await scoreOf("TMU-2458", "TMU-2459");
    await c.query("UPDATE claims SET match_id = $1 WHERE kode = 'KLM-0001'", [mAirpods?.id ?? null]);
    await c.query("UPDATE claims SET match_id = $1 WHERE kode = 'KLM-0002'", [mTumbler?.id ?? null]);

    // -- Notifikasi (seedNotifications) ---------------------------------------
    const notif = async (user: string, type: string, title: string, body: string, link: object, read: boolean, at: Date) =>
      c.query(
        `INSERT INTO notifications (user_id, type, title, body, link, read_at, created_at)
         VALUES ($1, $2, $3, $4, $5, $6, $7)`,
        [usr[user], type, title, body, JSON.stringify(link), read ? at : null, at],
      );
    if (mAirpods) {
      await notif("maysha", "match", `Kecocokan baru ${mAirpods.score}%`, "AirPods Pro Gen 2 cocok dengan laporanmu.", { route: "item", refId: "TMU-2481" }, false, wibAt(0, "09:50"));
    }
    if (mBackpack) {
      await notif("maysha", "match", `Kecocokan baru ${mBackpack.score}%`, "Tas Ransel Navy cocok dengan laporanmu.", { route: "item", refId: "TMU-2459" }, false, wibAt(-3, "09:00"));
    }
    await notif("maysha", "chat", "Pesan dari Dimas", "Kita bisa atur serah terima.", { route: "chat-room", refId: convDimas }, false, wibAt(0, "10:28"));
    await notif("maysha", "appointment", "Jadwal disetujui", "Serah terima KTM dijadwalkan besok pukul 14.00 di Lobby FISIP.", { route: "appointment", refId: "TRX-UNAIR-90242" }, true, wibAt(-3, "09:20"));
    await notif("dimas", "claim", "Klaim disetujui", "Klaim AirPods Pro Gen 2 telah kamu setujui. Atur serah terima di chat.", { route: "chat-room", refId: convDimas }, true, wibAt(0, "10:20"));

    // -- Simpanan -------------------------------------------------------------
    await c.query("INSERT INTO saved_items (user_id, report_id) VALUES ($1, $2)", [usr.maysha, rep["TMU-2466"]]);

    // -- Log aktivitas admin (AdminMore → admin-logs) -------------------------
    const logs: [string, string, string, string][] = [
      ["report.verify", "report", "TMU-2481", "Memverifikasi laporan #TMU-2481"],
      ["inventory.move", "inventory", "INV-082", "Memperbarui lokasi inventaris"],
      ["user.activate", "user", usr.rani!, "Mengaktifkan akun pengguna"],
      ["user.suspend", "user", usr.suspended!, "Menangguhkan akun Andi Firmansyah"],
    ];
    for (const [i, [action, type, ref, desc]] of logs.entries()) {
      await c.query(
        `INSERT INTO admin_activity_logs (admin_id, action, entity_type, entity_ref, description, created_at)
         VALUES ($1, $2, $3, $4, $5, now() - make_interval(hours => $6))`,
        [usr.admin, action, type, ref, desc, i + 1],
      );
    }
    await c.query(
      `INSERT INTO admin_activity_logs (admin_id, action, entity_type, entity_ref, description, created_at)
       VALUES ($1, 'match_config.update', 'match_config', '1', 'Mengubah ambang matching menjadi 75%', now() - interval '5 hours')`,
      [usr.superAdmin],
    );

    await c.query("COMMIT");
    log(
      `Seed selesai: ${Object.keys(usr).length} akun, ${Object.keys(rep).length} laporan, ` +
        `${Object.keys(inv).length} inventory, 3 klaim, 3 percakapan, 2 serah terima, ` +
        `${matching.matches} match (AirPods ${mAirpods?.score ?? "-"}%, tumbler ${mTumbler?.score ?? "-"}%, ` +
        `tas ${mBackpack?.score ?? "-"}%).`,
    );
  } catch (err) {
    await c.query("ROLLBACK").catch(() => {});
    throw err;
  } finally {
    await c.end();
  }
}
