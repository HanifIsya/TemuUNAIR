# TemuUNAIR — Backend

API untuk aplikasi Flutter TemuUNAIR. **Next.js 15 (App Router, route handlers saja) + TypeScript 5 + PostgreSQL 16.**

- Desain data & status: [`../docs/backend-design.md`](../docs/backend-design.md)
- Kontrak endpoint: [`../docs/api-contract.md`](../docs/api-contract.md)

## Menjalankan

Butuh Node.js 20+ dan Docker (atau PostgreSQL 16 lokal).

```bash
# dari root repo
docker compose up -d                 # PostgreSQL 16 di localhost:5432
# port 5432 sudah dipakai? → POSTGRES_PORT=5433 docker compose up -d  (lalu ganti port di .env)

cd backend
cp .env.example .env                 # isi JWT_SECRET (≥ 32 karakter acak) & sesuaikan DATABASE_URL
npm install
npm run db:migrate                   # menerapkan db/migrations/*.sql yang belum jalan
npm run db:seed                      # ⚠️ MENGHAPUS semua data lalu mengisi data demo
npm run dev                          # http://localhost:3000
```

| Skrip | Fungsi |
|---|---|
| `npm run dev` | Server pengembangan di port 3000 |
| `npm run build` / `npm start` | Build & jalankan mode produksi |
| `npm run typecheck` | `tsc --noEmit` |
| `npm run db:migrate` | Terapkan migrasi baru (tercatat di tabel `schema_migrations`) |
| `npm run db:seed` | Isi ulang data demo (destruktif) |
| `npm run db:reset` | Migrasi + seed |
| `npm run test:api` | Uji end-to-end via HTTP (lihat di bawah) |

Urutan wajib sebelum menyatakan fitur selesai: `npm run typecheck && npm run build && npm run test:api`.

## Akun demo (hasil `db:seed`)

| Peran | NIM/NIP | Kata sandi | Catatan |
|---|---|---|---|
| Admin | `198806122019032001` | `admin12345` | Putri Rahmawati — lokasi penugasan Kampus B |
| Super admin | `197905102005011002` | `admin12345` | Bambang Setiawan — boleh ubah kategori & konfigurasi matching |
| User | `042211533001` | `password123` | Maysha Putri (FST) — akun utama di FE |
| User | `152211133002` | `password123` | Dimas Arya Pratama (Vokasi) |
| User | `082211633003` | `password123` | Rani Nabila Putri (FST) |
| User | `032211133004` | `password123` | Satria Wibowo (Hukum) |
| User (ditangguhkan) | `012211133047` | `password123` | Andi Firmansyah — login ditolak 403 |

Isi seed mengikuti `lib/app/seed.dart` (TMU-2481, TMU-2474, TMU-2466, TMU-2458, TMU-2449; INV-091, INV-088,
INV-082, INV-079; percakapan dengan Dimas/Rani/Satria; notifikasi), dengan penyesuaian agar sesuai aturan desain:

- INV-082 di FE tertaut ke laporan **hilang** TMU-2458; inventory hanya untuk laporan temuan, jadi ditambah laporan
  temuan titipan **TMU-2459** (Tas Ransel Navy) yang cocok 91% dengan TMU-2458.
- Percakapan hanya ada dari klaim yang disetujui → KLM-0001 (AirPods, Maysha↔Dimas), KLM-0002 (tumbler, Rani↔Maysha;
  ditambah laporan temuan **TMU-2475** milik Maysha), KLM-0003 (KTM, Maysha↔Satria).
- Serah terima TRX-UNAIR-90241 (menunggu konfirmasi) dan TRX-UNAIR-90242 (terjadwal besok 14.00 di Lobby FISIP).
- TMU-2490 (menunggu verifikasi) untuk demo verifikasi admin.
- Waktu dibuat relatif terhadap hari seed dijalankan (WIB).
- Gambar demo disalin dari `../assets/images` ke `storage/uploads`.

## Uji API (`npm run test:api`)

Vitest + `fetch` terhadap server sungguhan:

1. Membuat database uji `<nama DATABASE_URL>_test` (atau `TEST_DATABASE_URL`) bila belum ada, migrasi, lalu seed ulang.
   Database pengembangan **tidak** disentuh.
2. Menjalankan `next start` di port 3999 (`TEST_PORT`) dengan database uji — karena itu `npm run build` harus jalan dulu.
   Bila server sudah berjalan, set `TEST_BASE_URL` (server itu harus memakai database uji).

Cakupan saat ini:

- `auth.test.ts` (Prompt 1): login sukses/gagal/validasi/akun ditangguhkan, portal admin, role dari DB (bukan dari
  token/UI), token rusak/kedaluwarsa/salah tanda tangan → 401, user ke endpoint admin → 403, profil (`/api/me`),
  logout membatalkan semua sesi, CORS.
- `reports.test.ts` (Prompt 2): buat laporan lost/found (found tanpa foto/ciri khusus/kondisi → 422), laporan baru
  tidak publik sebelum diverifikasi, verifikasi/tolak admin + batas wilayah (403) + super admin, privasi ciri khusus
  & nama publik "Dimas A." (detail, list, pencarian), filter/paginasi, edit/batal sesuai status, riwayat status, flag.
- `uploads.test.ts` (Prompt 2): magic bytes (JPEG/PNG/WebP, teks berekstensi .png ditolak), batas 5 MB, berkas private
  hanya pengunggah/admin (lainnya 404), path traversal → 404, autofill `available:false`.
- `profile-saved-notifications.test.ts` (Prompt 2): `/api/meta`, `/api/me/summary`, `/api/me/settings`, simpanan
  idempoten, notifikasi (list, filter, unread-count, read, read-all).

## Struktur

```
backend/
├── db/migrations/        # SQL berurutan (0001_init.sql = semua tabel)
├── scripts/              # migrate.ts, seed.ts (+ lib/ dipakai juga oleh test)
├── src/
│   ├── middleware.ts     # CORS (CORS_ORIGINS)
│   ├── lib/              # env, db, http (respons/error/zod), auth (JWT, requireUser/Admin), status, users,
│   │                     # reports (query/serializer/privasi/status), storage (StorageDriver), uploads,
│   │                     # locations (wilayah admin), notifications, activity (log admin), hooks
│   ├── app/api/          # route handlers /api/*
│   └── app/uploads/      # GET /uploads/{fileKey} (berkas dari StorageDriver)
├── storage/uploads/      # berkas unggahan (tidak di-commit)
└── tests/api/            # uji end-to-end
```

## Konvensi

- Respons sukses `{ "data": ... }`, gagal `{ "error": "pesan", "details"?: ... }` dengan status 400/401/403/404/409/422.
- Auth: `Authorization: Bearer <JWT>` (HS256, iss `temuunair`). Role, status akun, dan `token_version` selalu dibaca
  ulang dari DB pada setiap request. Logout & penangguhan menaikkan `token_version` → semua token lama 401.
- Status disimpan sebagai kode (`src/lib/status.ts` berisi label Indonesia).
- `ciri_khusus`/`nomor_seri` tidak pernah dikirim ke selain pelapor & admin.
- Migrasi yang sudah tercatat **jangan diubah**; buat file baru `000N_*.sql`.
