# CLAUDE.md — TemuUNAIR

Konteks proyek untuk Claude Code. Taruh file ini di root repo `TemuUNAIR`.

## Struktur repo
- `/` (root) → aplikasi **Flutter** buatan tim FE (package `isit`). State masih mock di `lib/app/app_state.dart` + `lib/app/seed.dart`.
  Model data: `lib/app/models.dart` (Report, InventoryItem, Conversation, Message, AppNotification).
- `/backend` → **Next.js 15 (App Router, Route Handlers saja) + TypeScript + PostgreSQL**. Dibangun bertahap; prompt diberikan langsung per sesi.
- **Sumber kebenaran: `docs/backend-design.md` dan `docs/api-contract.md`. Setiap keputusan/perubahan perilaku wajib dicatat di sana.**
- `/docs` → desain backend (`backend-design.md`) & kontrak API (`api-contract.md`).
- `README.md` root = spesifikasi produk. **Encoding-nya UTF-16** — baca dengan `iconv -f UTF-16 -t UTF-8 README.md`.

## Aturan kerja
- Jangan mengubah UI Flutter (`lib/screens`, `lib/app/widgets.dart`, `theme.dart`) kecuali di fase integrasi dan diminta eksplisit.
- Kerjakan di branch `feat/backend`. JANGAN menjalankan git add/commit/push atau perintah git yang mengubah riwayat — commit dilakukan manual oleh tim. Di akhir tugas tampilkan file yang berubah + saran pesan commit tanpa Co-Authored-By/atribusi AI, lalu berhenti.
- Setelah setiap fitur: jalankan `npm run typecheck`, `npm run build`, dan skrip uji (`npm run test:unit` + `npm run test:api`). Jangan bilang selesai kalau ada yang gagal.
- Rahasia hanya di `backend/.env` (jangan di-commit). Sediakan `backend/.env.example`.

## Konvensi backend
- TypeScript **5.x** (jangan TypeScript 7/native — Next.js gagal membaca tsconfig dan alias `@/` tidak ter-resolve).
- Akses DB: `pg` + SQL eksplisit (atau Drizzle bila tim setuju). Migrasi berupa file SQL berurutan di `backend/db/migrations/`.
- Validasi input dengan Zod. Semua respons: `{ "data": ... }` atau `{ "error": "pesan", "details"?: ... }` dengan status HTTP yang benar (400/401/403/404/409/422).
- Auth: login NIM/NIP + password (bcrypt) → JWT di header `Authorization: Bearer`. Role (`user` | `admin`) **selalu** dibaca dari DB/token, tidak pernah dari input UI.
- ID tampilan mengikuti FE: laporan `TMU-xxxx`, inventory `INV-xxx`. Simpan sebagai kolom `kode` unik di samping primary key integer.
- Status disimpan sebagai kode mesin (snake_case) + backend menyediakan label Indonesia yang dipakai FE (lihat tabel status di `docs/backend-design.md` §4).
- Data sensitif barang temuan (`ciri_khusus`, nomor seri) **tidak pernah** dikirim ke pengguna selain penemu & admin.
- Chat lock berlaku **per percakapan/transaksi**, bukan per laporan.
- Skor matching hanya rekomendasi, bukan bukti kepemilikan. Bobot & ambang batas disimpan di tabel konfigurasi yang bisa diubah admin.
- CORS diizinkan untuk Flutter web (`CORS_ORIGINS` di `.env`).

## Perintah
```bash
docker compose up -d          # PostgreSQL 16 di localhost:5432
cd backend && npm install
npm run db:migrate && npm run db:seed
npm run dev                   # http://localhost:3000
npm run test:api              # uji alur end-to-end via HTTP
```
