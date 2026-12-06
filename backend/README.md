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
| `npm run test:unit` | Unit test fungsi murni (matching), tanpa server/DB |
| `npm run test:api` | Uji end-to-end via HTTP (lihat di bawah) |
| `npm run matches:recompute` | Hitung ulang semua match dengan `match_config` saat ini (tanpa notifikasi; `-- --notify` untuk mengirim) |

Urutan wajib sebelum menyatakan fitur selesai: `npm run typecheck && npm run build && npm run test:unit && npm run test:api`.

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
- Laporan hilang **TMU-2480** (AirPods Pro, milik Maysha) ditambahkan sebagai pasangan TMU-2481, sesuai notifikasi FE
  "AirPods Pro Gen 2 cocok dengan laporanmu"; KLM-0001 menautkannya.
- **Skor match tidak ditulis manual** — seed menjalankan mesin matching setelah data masuk. Hasil saat ini
  (leksikal, tanpa AI): AirPods TMU-2480↔2481 **93%** (FE: 95%), tumbler TMU-2474↔2475 **94%** (FE: 87%),
  tas TMU-2458↔2459 **95%** (FE: 91%). Notifikasi seed "Kecocokan baru …%" memakai angka hasil hitung.
- Waktu dibuat relatif terhadap hari seed dijalankan (WIB). Kejadian "hari ini" yang jamnya belum lewat saat seed
  dijalankan dipadatkan ke satu jam terakhir sebelum sekarang (tidak ada pesan/riwayat bertanggal di masa depan).
- Setiap percakapan seed diawali pesan sistem yang sama dengan buatan backend (pembuka + panduan aman).
- Gambar demo disalin dari `../assets/images` ke `storage/uploads`.

## Uji API (`npm run test:api`)

Vitest + `fetch` terhadap server sungguhan:

1. Membuat database uji `<nama DATABASE_URL>_test` (atau `TEST_DATABASE_URL`) bila belum ada, migrasi, lalu seed ulang.
   Database pengembangan **tidak** disentuh.
2. Menjalankan `next start` di port 3999 (`TEST_PORT`) dengan database uji — karena itu `npm run build` harus jalan dulu.
   Bila server sudah berjalan, set `TEST_BASE_URL` (server itu harus memakai database uji).

Cakupan saat ini:

- `admin.test.ts` (Prompt 5): barang titipan → laporan + inventory terhubung dalam satu transaksi (kegagalan di tengah
  disimulasikan dengan trigger DB → tidak ada data setengah jadi), laporan atas nama pengguna, daftar/PATCH laporan &
  transisi status, inventory (POST/PATCH/riwayat, aturan status), flag, kategori, dashboard, log aktivitas, analitik
  dengan dataset terkendali (Maret 2024, angka dihitung manual), status akun (token lama 401, login 403, aturan admin),
  batas wilayah di semua endpoint ubah admin (super admin lolos).
- `auth.test.ts` (Prompt 1): login sukses/gagal/validasi/akun ditangguhkan, portal admin, role dari DB (bukan dari
  token/UI), token rusak/kedaluwarsa/salah tanda tangan → 401, user ke endpoint admin → 403, profil (`/api/me`),
  logout membatalkan semua sesi, CORS.
- `reports.test.ts` (Prompt 2): buat laporan lost/found (found tanpa foto/ciri khusus/kondisi → 422), laporan baru
  tidak publik sebelum diverifikasi, verifikasi/tolak admin + batas wilayah (403) + super admin, privasi ciri khusus
  & nama publik "Dimas A." (detail, list, pencarian), filter/paginasi, edit/batal sesuai status, riwayat status, flag.
- `uploads.test.ts` (Prompt 2): magic bytes (JPEG/PNG/WebP, teks berekstensi .png ditolak), batas 5 MB, berkas private
  hanya pengunggah/admin (lainnya 404), path traversal → 404, autofill `available:false`.
- `claims-handover.test.ts` (Prompt 4): alur penuh laporan → klaim → approve → chat → jadwal → accept → QR → scan →
  chat terkunci → rating; sengketa (penemu 403, admin memutuskan), klaim ditahan & kembali ke antrian setelah batal,
  klaim tertahan ditolak otomatis; approve & scan bersamaan (hanya satu sukses); QR dirotasi/kedaluwarsa/pemindai lain;
  kedaluwarsa lazy; referenceCiriKhusus tidak pernah ke pengklaim; lampiran chat private; retrieval manual admin.
  Uji ini memakai koneksi langsung ke DB uji hanya untuk mensimulasikan waktu berlalu.
- `matching.test.ts` (Prompt 3): match terbentuk saat pasangan dibuat, visibilitas sebelum/sesudah verifikasi,
  notifikasi sekali per pasangan, status potensi_cocok ⇄ aktif/menunggu_klaim, laporan dibatalkan → match diabaikan,
  detail match tanpa ciri khusus, skor & rekomendasi & `sort=score`, match-config (403/422, bobot & ambang), PATCH
  admin dengan batas wilayah.
- `tests/unit/score.test.ts` (`test:unit`): leksikal (contoh README "Dompet hitam" ↔ "Black wallet" ↔ "Tempat kartu
  warna gelap"), warna, lokasi, waktu, normalisasi bobot, band, embedding, ciri khusus bukan input.
- `tests/unit/ai.test.ts` (`test:unit`): AiService terhadap server tiruan — respons valid, token Bearer, respons tidak
  sesuai kontrak / HTTP 500 / timeout 15 detik → `null` (fallback).
- `profile-saved-notifications.test.ts` (Prompt 2): `/api/meta`, `/api/me/summary`, `/api/me/settings`, simpanan
  idempoten, notifikasi (list, filter, unread-count, read, read-all).

## Status implementasi

Semua endpoint di `docs/api-contract.md` §11 sudah ada dan teruji (`/api` dihilangkan dari path):

| # | Endpoint | Status |
|---|---|---|
| 1–3 | `POST /auth/login`, `GET /auth/me`, `POST /auth/logout` | ✓ |
| 4–7 | `GET/PATCH /me`, `PATCH /me/settings`, `GET /me/summary`, `GET /meta` | ✓ |
| 8–10 | `POST /uploads`, `GET /uploads/{fileKey}`, `POST /ai/autofill` | ✓ (autofill `available:false` tanpa layanan AI) |
| 11–20 | laporan: `GET/POST /reports`, `/reports/recommendations`, `GET/PATCH /reports/{kode}`, `/cancel`, `/history`, `/matches`, `/flags`, `/claims`, `GET /matches/{id}`, `GET /me/reports` | ✓ |
| 21 | `GET /me/saved`, `PUT/DELETE /me/saved/{kode}` | ✓ |
| 22–24 | klaim: `GET /me/claims`, `GET /claims/{kode}`, `/approve`, `/reject`, `/cancel` | ✓ |
| 25–28 | chat: `GET /conversations`, `GET /conversations/{id}`, `GET/POST /messages`, `POST /read`, `POST /handovers` | ✓ (polling `after=`) |
| 29–34 | serah terima: `GET /handovers/{kode}`, `/accept`, `/reject`, `/qr`, `POST /handovers/scan`, `/rating`, `GET /me/handovers` | ✓ |
| 35–36 | notifikasi: list, unread-count, read, read-all | ✓ |
| 37 | `GET /admin/dashboard` | ✓ |
| 38–40 | `GET/POST /admin/reports`, `GET/PATCH /admin/reports/{kode}`, `/verify`, `/reject` | ✓ |
| 41–44 | `GET/POST /admin/inventory`, `GET/PATCH /admin/inventory/{kode}`, `/history`, `/retrieval` | ✓ |
| 45 | `GET /admin/claims` | ✓ |
| 46 | `GET/POST /admin/categories`, `PATCH /admin/categories/{id}` | ✓ |
| 47–48 | `GET /admin/matches`, `PATCH /admin/matches/{id}`, `GET/PUT /admin/match-config` | ✓ |
| 49–50 | `GET /admin/users`, `GET /admin/users/{id}`, `POST /admin/users/{id}/status` | ✓ |
| 51 | `GET /admin/analytics` | ✓ |
| 51 | `GET /admin/analytics/export` | **501** — fase akhir |
| 52 | `GET /admin/activity-logs` | ✓ |
| 53 | `GET /admin/flags`, `PATCH /admin/flags/{id}` | ✓ |
| — | utilitas `GET /health`, `GET /admin/health` | ✓ |

**Perlu konfigurasi untuk aktif:**
- **Layanan AI (YOLO/CLIP)** — implementasi ada di `../ai-service`; perlu deploy dan konfigurasi `AI_SERVICE_URL` /
  `AI_SERVICE_TOKEN`. Tanpa konfigurasi itu, autofill `available:false` dan matching memakai kemiripan leksikal.

**Sengaja ditunda:**
- **SSO UNAIR / Cybercampus OnePass** — login masih NIM/NIP + kata sandi lokal (bcrypt); integrasi resmi belum tersedia.
- **Ekspor analitik PDF/Excel** — `GET /admin/analytics/export` menjawab 501.
- **Realtime chat (SSE/WebSocket)** — saat ini polling `GET /conversations/{id}/messages?after=<id>`; rencana migrasi
  di backend-design §5.3.
- **Push notification perangkat** (FCM) — notifikasi saat ini in-app.
- **Integrasi Flutter** — FE masih memakai data mock; daftar TODO di backend-design §7.

## Struktur

```
backend/
├── db/migrations/        # SQL berurutan (0001_init.sql = semua tabel)
├── scripts/              # migrate.ts, seed.ts (+ lib/ dipakai juga oleh test)
├── src/
│   ├── middleware.ts     # CORS (CORS_ORIGINS)
│   ├── lib/              # env, db, http (respons/error/zod), auth (JWT, requireUser/Admin), status, users,
│   │                     # reports (query/serializer/privasi/status), storage (StorageDriver), uploads,
│   │                     # locations (wilayah admin), notifications, activity (log admin), hooks,
│   │                     # ai (AiService), matching/ (score.ts murni, lexical.ts, engine.ts DB, dto.ts),
│   │                     # claims, conversations, handovers, inventory, locks, analytics, admin-*, flags, categories
│   ├── app/api/          # route handlers /api/* (admin/* = fitur admin)
│   └── app/uploads/      # GET /uploads/{fileKey} (berkas dari StorageDriver)
├── storage/uploads/      # berkas unggahan (tidak di-commit)
├── tests/api/            # uji end-to-end (test:api)
└── tests/unit/           # unit test fungsi murni (test:unit)
```

## Konvensi

- Respons sukses `{ "data": ... }`, gagal `{ "error": "pesan", "details"?: ... }` dengan status 400/401/403/404/409/422.
- Auth: `Authorization: Bearer <JWT>` (HS256, iss `temuunair`). Role, status akun, dan `token_version` selalu dibaca
  ulang dari DB pada setiap request. Logout & penangguhan menaikkan `token_version` → semua token lama 401.
- Status disimpan sebagai kode (`src/lib/status.ts` berisi label Indonesia).
- `ciri_khusus`/`nomor_seri` tidak pernah dikirim ke selain pelapor & admin.
- Migrasi yang sudah tercatat **jangan diubah**; buat file baru `000N_*.sql`.
