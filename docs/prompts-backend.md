# Prompt Claude Code — Backend TemuUNAIR

Repo FE: https://github.com/HanifIsya/TemuUNAIR (Flutter, data masih mock).
Target: backend **Next.js 15 + PostgreSQL** di folder `backend/` dalam repo yang sama.

Cara pakai: jalankan Prompt 0 dulu, lalu **satu prompt per sesi** (Prompt 1 → 6). Setelah tiap prompt, cek hasil
uji yang dilaporkan Claude Code, **commit & push manual** (lihat "Commit manual" di bawah), baru lanjut.
Claude Code diinstruksikan untuk TIDAK commit/push, supaya kontributor di GitHub hanya anggota tim. Kalau sesinya sudah panjang, ketik `/clear` sebelum prompt berikutnya
— konteks penting sudah ada di `CLAUDE.md`.

---

## Persiapan (di terminal, sebelum membuka Claude Code)

```bash
git clone https://github.com/HanifIsya/TemuUNAIR.git
cd TemuUNAIR
git checkout -b feat/backend
mkdir -p docs
# salin dua file dari chat ini:
#   CLAUDE.md               -> root repo
#   prompts-backend.md      -> docs/prompts-backend.md
claude
```

Butuh: Node.js 20+, Docker (atau PostgreSQL 16 lokal), dan Flutter (hanya untuk Prompt 6).

Pengaman tambahan (opsional) — buat `.claude/settings.local.json` di root repo supaya Claude Code
minta izin dulu kalau mencoba commit/push, dan tidak menambahkan atribusi:

```json
{
  "includeCoAuthoredBy": false,
  "permissions": {
    "deny": ["Bash(git commit:*)", "Bash(git push:*)"]
  }
}
```
(`settings.local.json` otomatis di-ignore git, jadi tidak ikut ter-push.)

### Commit manual (setiap selesai satu prompt)

```bash
git status                     # cek file yang berubah; pastikan backend/.env TIDAK ada
git add docs backend docker-compose.yml CLAUDE.md
git commit -m "feat(backend): <pakai saran pesan dari Claude Code>"
git push -u origin feat/backend          # -u cukup sekali di push pertama
```
Pastikan `git config user.name` dan `user.email` sudah akun GitHub kamu.

---

## Prompt 0 — Audit FE & rancang kontrak API

```
Baca CLAUDE.md dulu. Lalu pelajari repo ini tanpa mengubah kode Flutter:
1. Baca README.md (UTF-16: pakai `iconv -f UTF-16 -t UTF-8 README.md`) bagian 3–8.
2. Baca lib/app/models.dart, lib/app/app_state.dart, lib/app/seed.dart, dan scan lib/screens/*.dart
   untuk mencatat data apa saja yang ditampilkan/diinput di tiap layar (route di lib/main.dart).

Hasilkan dua dokumen:
- docs/backend-design.md:
  a) ERD (mermaid) — minimal: users, categories, reports (type lost|found, source user|admin_titip),
     report_status_history, inventory_items, inventory_history, matches, match_config,
     claims, conversations, messages, handovers (QR), notifications, saved_items, admin_activity_logs.
  b) Tabel pemetaan "layar Flutter → endpoint" untuk semua route di main.dart.
  c) Daftar status (kode mesin + label Indonesia) untuk report, claim, handover, inventory, conversation.
     Label harus selaras dengan README 5.3 dan status yang dipakai di seed.dart.
- docs/api-contract.md: semua endpoint (method, path, auth/role, body, contoh respons JSON
  yang field-nya cocok dengan models.dart).

Jangan menulis kode backend dulu. Tunjukkan ringkasan keputusan penting & hal yang ambigu
dari README supaya bisa saya putuskan sebelum lanjut.
```

---

## Prompt 1 — Fondasi: Next.js, DB, migrasi, auth

```
Ikuti CLAUDE.md, docs/backend-design.md, dan docs/api-contract.md.

Buat folder backend/ berisi Next.js 15 (App Router, route handlers saja, tanpa UI), TypeScript 5,
pg, zod, bcryptjs, jose. Tambahkan docker-compose.yml di root (postgres:16).

Kerjakan:
1. Migrasi SQL di backend/db/migrations/ untuk SEMUA tabel di desain + skrip `db:migrate`
   (mencatat migrasi yang sudah jalan) dan `db:seed`.
2. Seed meniru lib/app/seed.dart (laporan TMU-2481 dst., inventory INV-091 dst., percakapan dimas/rani/satria,
   notifikasi) + akun demo: 1 admin (NIP) dan 3 user (NIM). Password dicatat di README backend.
3. lib/db.ts, lib/http.ts (helper respons + error handler + zod), lib/auth.ts (bcrypt, JWT, requireUser, requireAdmin).
4. Endpoint: POST /api/auth/login (NIM/NIP + password; tolak akun suspended/blocked), GET /api/auth/me,
   POST /api/auth/logout (opsional: blacklist token / cukup no-op), PATCH /api/auth/me (edit profil sesuai izin).
5. middleware.ts untuk CORS.
6. Skrip uji `npm run test:api` (bash + curl + jq, atau vitest + fetch) yang menguji login sukses/gagal,
   role check (user ke endpoint admin = 403), dan token kedaluwarsa/invalid = 401.

Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 2 — Laporan, upload foto, kategori, pencarian, simpanan

```
Lanjutkan backend sesuai api-contract.md.

1. Kategori: GET /api/categories.
2. Upload: POST /api/uploads (multipart, jpg/png/webp ≤ 5MB) → URL publik. Simpan di backend/storage/uploads
   dan sajikan lewat route GET /uploads/[file] (jangan di public/, karena `next start` tidak menyajikan file baru).
   Buat abstraksi storage supaya nanti bisa diganti Supabase Storage/S3.
3. Laporan (lost & found), dengan field sesuai README 5.4 A & B (termasuk tanggal + perkiraan waktu,
   kondisi barang untuk found, ciri_khusus):
   - POST /api/reports (status awal: menunggu_verifikasi atau aktif — ikuti keputusan di design doc)
   - GET /api/reports/mine?type=all|lost|found  (Laporan Saya)
   - GET /api/reports/:kode   (ciri_khusus disembunyikan kecuali pemilik/admin)
   - PATCH /api/reports/:kode (hanya pemilik, hanya pada status yang boleh diedit)
   - POST /api/reports/:kode/cancel
   - GET /api/reports/:kode/history (riwayat perubahan status)
   - GET /api/search?q=&category=&color=&location=&type=&date_from=&date_to= (Beranda & Search; ILIKE
     dulu, siapkan kolom tsvector untuk full-text Indonesia)
   - GET /api/home (rekomendasi untuk beranda: laporan terbaru + kecocokan saya)
4. Simpanan: POST/DELETE /api/saved/:kode, GET /api/saved.
5. Notifikasi: GET /api/notifications, PATCH /api/notifications/:id/read, PATCH /api/notifications/read-all.
6. Setiap perubahan status laporan wajib tercatat di report_status_history.
7. Tambah kasus uji ke test:api: buat laporan, edit, batal, pencarian, privasi ciri_khusus.

Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 3 — Smart Matching (rule-based dulu, siap AI)

```
Implementasikan matching sesuai README bagian 7, tapi TANPA model AI dulu.

1. backend/src/lib/matching/: fungsi murni `scoreMatch(lost, found, config)` yang mengembalikan
   skor 0–100 + rincian per komponen: attribute (kategori, warna), text (kemiripan teks nama+deskripsi+ciri —
   tokenisasi, stopword Indonesia, sinonim sederhana: hp=ponsel, dompet=wallet, dll.), location, time.
   Komponen `visual` dan `semantic` disediakan sebagai slot yang saat ini bernilai null dan tidak dihitung
   (bobotnya dinormalisasi ulang). Tulis unit test untuk fungsi ini.
2. Bobot dan ambang (high_confidence, needs_review, minimum_score) dibaca dari tabel match_config.
   Endpoint admin: GET/PATCH /api/admin/match-config.
3. Setiap laporan baru/diubah → jalankan matching ke laporan aktif berlawanan jenis (60 hari),
   simpan ke tabel matches (upsert), kelompokkan high/review/low, kirim notifikasi ke kedua pihak
   untuk high confidence.
4. Endpoint: GET /api/matches?for=:kode, GET /api/matches/:id (tampilan perbandingan sesuai README 7.5:
   atribut yang sesuai & yang berbeda; tanpa membuka data sensitif).
5. Admin: GET /api/admin/matching (monitoring) + PATCH /api/admin/matching/:id (approve/reject review).
6. Siapkan antarmuka `AiService` (POST ke AI_SERVICE_URL kalau di-set) untuk smart auto-fill
   (POST /api/ai/autofill dengan URL foto → saran nama/kategori/warna). Jika AI_SERVICE_URL kosong,
   kembalikan 503 dengan pesan jelas — jangan pura-pura ada AI.

Tambah uji. Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 4 — Klaim, chat, jadwal temu, QR serah terima

```
Implementasikan README bagian 5.5 dan 8.

1. Klaim verifikasi kepemilikan: POST /api/claims (bukti + jawaban ciri khusus + foto opsional),
   GET /api/claims/:id, PATCH bukti tambahan, POST /api/claims/:id/decision (approve|reject|request_more)
   oleh penemu atau admin. Lebih dari satu klaim terbuka untuk barang yang sama → status sengketa,
   hanya admin yang memutuskan. Klaim yang disetujui otomatis menolak klaim lain untuk barang itu.
2. Percakapan: dibuat per transaksi/kandidat (bukan per laporan). GET /api/conversations (list dengan preview,
   unread, transaction status), GET /api/conversations/:id/messages?after=, POST pesan.
   Polling dulu; tulis catatan cara pindah ke WebSocket/SSE.
3. Jadwal temu: POST /api/handovers/:id/appointment (waktu + titik aman kampus + metode langsung/titip admin).
4. QR: buat token acak sekali pakai per handover. Pemilik (seeker) melihat QR; penemu atau admin yang memindai:
   POST /api/handovers/scan { token } → validasi (salah token / sudah dipakai / bukan pihak berwenang → error
   yang dipakai layar qr-error), set handover selesai, laporan terkait selesai, inventory terkait "sudah_diambil",
   kirim pesan sistem, dan KUNCI hanya percakapan transaksi itu (read-only). POST pesan ke chat terkunci = 409.
5. Uji end-to-end lengkap: laporan → match → klaim → approve → chat → jadwal → scan → chat terkunci,
   plus: klaim ganda → sengketa → admin memutuskan, dan percakapan lain untuk laporan yang sama tetap aktif.

Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 5 — Admin: laporan, buat laporan titipan, inventory, akun, analitik, log

```
Implementasikan README bagian 6.

1. Manajemen laporan: GET /api/admin/reports (filter type, kategori, lokasi, status, q pada nama/kode),
   POST /api/admin/reports/:kode/verify | /reject {alasan} | PATCH status — semua tercatat di history.
2. Admin create report: POST /api/admin/reports dengan source = user_reported | dititipkan_admin.
   Untuk dititipkan_admin: SATU transaksi DB membuat laporan found + inventory_item yang terhubung,
   status "Tersimpan di Lost & Found". Admin tidak boleh menginput dua kali.
3. Inventory: GET (filter kategori/status/lokasi, search), GET detail, PATCH (kondisi, pindah lokasi
   penyimpanan: fakultas/gedung/ruangan/rak/kode), POST /api/admin/inventory/:kode/retrieval
   (verifikasi identitas pengambil, catat waktu) → update laporan & riwayat. Riwayat di inventory_history.
4. Akun: GET /api/admin/users (filter fakultas, prodi, status, q), GET detail (jumlah laporan/temuan, aktivitas),
   PATCH status aktif|suspended|blocked (wajib alasan untuk blocked).
5. Dashboard: GET /api/admin/dashboard (angka ringkasan, perlu tindakan, aktivitas terbaru).
6. Analitik: GET /api/admin/analytics?period=day|week|month|semester&from=&to=&location= berisi semua
   indikator README 6.4 (total, rata-rata waktu pengembalian, success rate, efektivitas matching,
   per kategori, per lokasi, tren, inventory). Semua dihitung dari data nyata.
7. Admin activity log: setiap aksi admin dicatat; GET /api/admin/logs.
8. Admin hanya mengelola laporan/inventory di lokasi penugasannya (kolom lokasi_penugasan di users) —
   kecuali super admin.

Uji semua, lalu rapikan docs/api-contract.md agar sesuai implementasi akhir.
Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 6 — Integrasi Flutter (setelah backend stabil)

```
Sekarang hubungkan aplikasi Flutter ke backend tanpa mengubah tampilan:
1. Tambah dependency http (atau dio) dan konfigurasi base URL via --dart-define=API_URL
   (default http://10.0.2.2:3000 untuk emulator Android).
2. Buat lapisan lib/data/ (api_client.dart + repository per fitur) yang memetakan JSON ke model di
   lib/app/models.dart. Ganti data seed di AppState dengan pemanggilan API secara bertahap per layar,
   pertahankan loading/error/empty state yang sudah ada di widget.
3. Simpan token (shared_preferences / flutter_secure_storage); 401 → expireSession() ke layar session-expired.
4. Tambah izin kamera + android:usesCleartextTraffic untuk dev; QR scanner pakai mobile_scanner, QR pakai qr_flutter.
5. Jalankan `flutter analyze` dan `flutter test` sampai bersih.
Kerjakan per layar. Setelah tiap layar berhenti, tampilkan file yang berubah + saran pesan commit;
saya commit manual lalu bilang "lanjut". Jangan commit/push sendiri.
```

---

## Tabel status acuan

> Diselaraskan dengan `docs/backend-design.md` §4 (sumber kebenaran). Kode disimpan di DB; label dikirim
> backend sebagai `statusLabel`. Selisih nama endpoint/aturan di teks Prompt 1–5 di atas dicatat di
> `docs/backend-design.md` §6.2 — bila berbeda, ikuti `backend-design.md` dan `api-contract.md`.

| Entitas | Kode | Label FE (`statusLabel`) |
|---|---|---|
| Laporan | `menunggu_verifikasi`, `aktif`, `menunggu_klaim`, `tersimpan_lnf`, `potensi_cocok`, `proses_verifikasi`, `menunggu_pertemuan`, `terjadwal`, `selesai`, `ditolak`, `dibatalkan` | Menunggu Verifikasi, Aktif, Menunggu Klaim, Tersimpan di Lost & Found, Menemukan Potensi Kecocokan, Dalam Proses Verifikasi, Menunggu Pertemuan, Terjadwal, Selesai, Ditolak, Dibatalkan |
| Klaim | `menunggu_verifikasi`, `disetujui`, `ditolak`, `dibatalkan`, `selesai` (+ flag `disputed` untuk sengketa) | Menunggu Verifikasi, Disetujui, Ditolak, Dibatalkan, Selesai |
| Serah terima | `menunggu_konfirmasi`, `terjadwal`, `selesai`, `dibatalkan`, `kedaluwarsa` | Menunggu Konfirmasi, Terjadwal, Selesai, Dibatalkan, Kedaluwarsa |
| Inventory | `tersimpan`, `menunggu_pengambilan`, `dijadwalkan_diambil`, `sudah_diambil`, `selesai`, `tidak_aktif` | Tersimpan, Menunggu Pengambilan, Dijadwalkan untuk Diambil, Sudah Diambil, Selesai, Tidak Aktif |
| Percakapan | `aktif`, `menunggu_jadwal`, `terjadwal`, `selesai`, `ditutup` | Aktif, Menunggu Jadwal, Terjadwal, Selesai, Ditutup |
| Akun | `aktif`, `ditangguhkan`, `diblokir` | Aktif, Ditangguhkan, Diblokir |
| Matching (band) | `tinggi`, `tinjau`, `rendah` | Potensi kecocokan tinggi, Perlu ditinjau, Kecocokan rendah |
| Matching (status) | `baru`, `ditinjau`, `diabaikan` | Baru, Ditinjau, Diabaikan |
