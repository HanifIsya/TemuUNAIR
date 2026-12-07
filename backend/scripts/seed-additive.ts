import "dotenv/config";
import { Client } from "pg";
import { hashPassword } from "../src/lib/password";

/**
 * Seed ADITIF untuk database yang SUDAH berisi data produksi.
 *
 * Berbeda dengan `db:seed` (scripts/lib/seed.ts) yang TRUNCATE seluruh tabel:
 *   - script ini TIDAK menghapus apa pun;
 *   - hanya menambah akun & lokasi yang belum ada (idempoten, aman dijalankan berulang);
 *   - data laporan/klaim/serah terima yang sudah ada tidak disentuh.
 *
 * Pakai:  npm run db:seed:additive
 */

const NEW_STUDENTS = [
  {
    nimNip: "187241005",
    name: "Rizaldi Rizki Saputra",
    email: "rizaldi.rizki@unair.ac.id",
    faculty: "Fakultas Vokasi",
    prodi: "Teknik Informatika",
  },
  {
    nimNip: "187241038",
    name: "Maysha Akmala Dina Azzahra",
    email: "maysha.akmala@unair.ac.id",
    faculty: "Fakultas Ilmu Sosial dan Ilmu Politik",
    prodi: "Ilmu Komunikasi",
  },
  {
    nimNip: "187241045",
    name: "Hanif Isya Annafi",
    email: "hanif.isya@unair.ac.id",
    faculty: "Fakultas Vokasi",
    prodi: "Teknik Informatika",
  },
  {
    nimNip: "187241111",
    name: "Abdul Hakim Fathur Rochman",
    email: "abdul.hakim@unair.ac.id",
    faculty: "Fakultas Ekonomi dan Bisnis",
    prodi: "Manajemen",
  },
] as const;

type LocDef = {
  name: string;
  kind: "kampus" | "gedung" | "titik";
  parent: string | null;
  meeting?: boolean;
  storage?: boolean;
};

/** Lokasi asli UNAIR. Urut: induk dulu supaya parent_id bisa di-resolve. */
const LOCATIONS: LocDef[] = [
  { name: "Kampus A", kind: "kampus", parent: null },
  { name: "Kampus B", kind: "kampus", parent: null },
  { name: "Kampus C", kind: "kampus", parent: null },

  // Kampus B (Mulyorejo / Airlangga)
  { name: "Kantor Rektorat", kind: "gedung", parent: "Kampus B" },
  { name: "Gedung Bina Pendidikan", kind: "gedung", parent: "Kampus B" },
  { name: "Perpustakaan Kampus B", kind: "gedung", parent: "Kampus B" },
  { name: "Perpustakaan Pusat", kind: "gedung", parent: "Kampus B" },
  { name: "Fakultas Ekonomi dan Bisnis", kind: "gedung", parent: "Kampus B" },
  { name: "FISIP UNAIR", kind: "gedung", parent: "Kampus B" },
  { name: "Fakultas Hukum", kind: "gedung", parent: "Kampus B" },
  { name: "Fakultas Psikologi", kind: "gedung", parent: "Kampus B" },
  { name: "Fakultas Vokasi", kind: "gedung", parent: "Kampus B" },
  { name: "Fakultas Ilmu Budaya", kind: "gedung", parent: "Kampus B" },
  { name: "Sekolah Pascasarjana", kind: "gedung", parent: "Kampus B" },
  { name: "Masjid Ulul Albab", kind: "gedung", parent: "Kampus B" },
  { name: "Airlangga Convention Center", kind: "gedung", parent: "Kampus B" },
  { name: "Asrama Mahasiswa", kind: "gedung", parent: "Kampus B" },

  // Kampus C (Mulyorejo)
  { name: "FST UNAIR", kind: "gedung", parent: "Kampus C" },
  { name: "Fakultas Kesehatan Masyarakat", kind: "gedung", parent: "Kampus C" },
  { name: "Fakultas Farmasi", kind: "gedung", parent: "Kampus C" },
  { name: "Fakultas Kedokteran Gigi", kind: "gedung", parent: "Kampus C" },
  { name: "Fakultas Kedokteran", kind: "gedung", parent: "Kampus C" },
  { name: "Fakultas Perikanan dan Kelautan", kind: "gedung", parent: "Kampus C" },
  { name: "Fakultas Kedokteran Hewan", kind: "gedung", parent: "Kampus C" },
  { name: "Rumah Sakit Universitas Airlangga", kind: "gedung", parent: "Kampus C" },

  // Kampus A (Dharmawangsa)
  { name: "RS Dr. Soetomo", kind: "gedung", parent: "Kampus A" },

  // Titik penting
  { name: "Kantor Lost & Found Kampus B", kind: "titik", parent: "Perpustakaan Kampus B", meeting: true, storage: true },
  { name: "Lobby Perpustakaan", kind: "titik", parent: "Perpustakaan Kampus B", meeting: true },
  { name: "Pos Satpam Kampus B", kind: "titik", parent: "Kampus B", meeting: true },
  { name: "Pos Satpam Kampus C", kind: "titik", parent: "Kampus C", meeting: true },
  { name: "Kantor Lost & Found FISIP", kind: "titik", parent: "FISIP UNAIR", storage: true },
  { name: "Lobby FISIP", kind: "titik", parent: "FISIP UNAIR", meeting: true },
  { name: "Kantor Lost & Found Kampus C", kind: "titik", parent: "Kampus C", meeting: true, storage: true },
  { name: "Kantin Pusat UNAIR", kind: "titik", parent: "Kampus B", meeting: true },
  { name: "Kantin FST", kind: "titik", parent: "FST UNAIR", meeting: true },
  { name: "Parkir Kampus B", kind: "titik", parent: "Kampus B", meeting: true },
  { name: "Parkir Kampus C", kind: "titik", parent: "Kampus C", meeting: true },
  { name: "Lobby Gedung Bina Pendidikan", kind: "titik", parent: "Gedung Bina Pendidikan", meeting: true },
  { name: "Lobby Fakultas Ekonomi dan Bisnis", kind: "titik", parent: "Fakultas Ekonomi dan Bisnis", meeting: true },
  { name: "Hall Masjid Ulul Albab", kind: "titik", parent: "Masjid Ulul Albab", meeting: true },
];

async function main() {
  const url = process.env.DATABASE_URL;
  if (!url) throw new Error("DATABASE_URL belum diset.");

  const c = new Client({ connectionString: url, ssl: { rejectUnauthorized: false } });
  await c.connect();

  try {
    await c.query("BEGIN");

    // --- Lokasi (idempoten, name UNIQUE) ---
    const idByName = new Map<string, string>();
    const existing = await c.query<{ id: string; name: string }>("SELECT id, name FROM locations");
    for (const r of existing.rows) idByName.set(r.name, r.id);

    let locAdded = 0;
    for (const l of LOCATIONS) {
      if (idByName.has(l.name)) continue;
      const parentId = l.parent ? idByName.get(l.parent) : null;
      if (l.parent && !parentId) throw new Error(`Induk lokasi tidak ditemukan: ${l.parent}`);
      const res = await c.query<{ id: string }>(
        `INSERT INTO locations (name, kind, parent_id, is_meeting_point, is_storage)
         VALUES ($1, $2, $3, $4, $5)
         ON CONFLICT (name) DO NOTHING
         RETURNING id`,
        [l.name, l.kind, parentId, l.meeting ?? false, l.storage ?? false],
      );
      if (res.rows[0]) {
        idByName.set(l.name, res.rows[0].id);
        locAdded++;
      }
    }

    // --- Mahasiswa (idempoten, nim_nip UNIQUE) ---
    const userHash = await hashPassword("password123");
    let userAdded = 0;
    for (const s of NEW_STUDENTS) {
      const res = await c.query<{ id: string }>(
        `INSERT INTO users (nim_nip, password_hash, name, email, role, civitas_type, faculty, study_program, status)
         VALUES ($1, $2, $3, $4, 'user', 'mahasiswa', $5, $6, 'aktif')
         ON CONFLICT (nim_nip) DO NOTHING
         RETURNING id`,
        [s.nimNip, userHash, s.name, s.email, s.faculty, s.prodi],
      );
      if (res.rows[0]) {
        userAdded++;
        console.log(`  + mahasiswa ${s.nimNip} ${s.name}`);
      } else {
        console.log(`  = sudah ada   ${s.nimNip} ${s.name}`);
      }
    }

    await c.query("COMMIT");
    console.log(`\nSelesai (aditif): ${userAdded} mahasiswa baru, ${locAdded} lokasi baru. Tidak ada data yang dihapus.`);
  } catch (err) {
    await c.query("ROLLBACK").catch(() => {});
    throw err;
  } finally {
    await c.end();
  }
}

main().catch((err) => {
  console.error("GAGAL:", err instanceof Error ? err.message : err);
  process.exit(1);
});