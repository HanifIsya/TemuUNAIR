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

## Prompt 2 — Laporan, berkas, meta, simpanan, notifikasi

```
Sumber kebenaran: docs/api-contract.md & docs/backend-design.md.

1. §3: GET /api/meta, PATCH /api/me/settings, GET /api/me/summary.
2. Berkas: POST /api/uploads (purpose → visibilitas, tabel uploads) + GET /uploads/{fileKey} lewat
   StorageDriver lokal di backend/storage/uploads. Private → Bearer + cek akses, selain itu 404.
   Validasi fileKey dengan regex, magic bytes (bukan cuma ekstensi), maks 5 MB.
3. POST /api/ai/autofill → { available:false } selama AI_SERVICE_URL kosong.
4. §4 laporan: GET /api/reports (filter, sort recent, paginasi, tidak pernah mencari di ciri_khusus),
   GET/PATCH /api/reports/{kode}, POST /api/reports, POST /api/reports/{kode}/cancel,
   GET /api/reports/{kode}/history, POST /api/reports/{kode}/flags, GET /api/me/reports, /api/me/saved.
   Privasi ciriKhusus/nomorSeri (key dihilangkan), nama publik "Dimas A.", canEdit/canCancel/canClaim
   dihitung server, setiap perubahan status masuk report_status_history.
5. POST /api/admin/reports/{kode}/verify dan /reject (cek wilayah canManage + activity log).
6. §8 notifikasi: list, unread-count, read, read-all.
7. Hook kosong onReportChanged(reportId) dipanggil saat laporan dibuat/diubah/diverifikasi (isi di Prompt 3).

Uji: lost & found (found tanpa foto/ciriKhusus → 422), laporan baru tidak publik sebelum diverifikasi,
admin luar wilayah → 403, ciriKhusus tidak bocor (detail, list, pencarian), edit/cancel sesuai status,
history, upload private 404 untuk orang lain, path traversal ditolak, simpanan idempoten, notifikasi.

Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 3 — Smart Matching, rekomendasi, AI auto-fill

```
Sumber kebenaran: docs/api-contract.md (§1.7, §3 autofill, §4, §9 Matching) & docs/backend-design.md
(§4.6 band, §5.1 visibilitas & notifikasi). Tanpa model AI dulu.

1. backend/src/lib/matching/: fungsi murni scoreMatch(lost, found, config) → skor 0–100 + komponen
   { semantic, attribute, visual, location, time } bernilai 0–1 atau null, matchedAttributes &
   differentAttributes. Saat ini: attribute (kategori, warna), location (hierarki locations), time
   (selisih occurred_date/time dalam date_window_days), semantic = kemiripan teks nama+deskripsi
   (tokenisasi, stopword Indonesia, sinonim sederhana: hp=ponsel, dompet=wallet, …). visual = null.
   Komponen null → bobotnya dinormalisasi ulang. ciri_khusus TIDAK dipakai untuk skor maupun
   ditampilkan. Unit test fungsi ini.
2. Isi hook onReportChanged: hitung ulang match laporan itu terhadap laporan berlawanan jenis yang belum
   final (termasuk menunggu_verifikasi) dalam date_window_days; upsert ke matches; band
   tinggi (≥ high_score) / tinjau (≥ min_score) / rendah. Hapus match yang tidak relevan lagi.
3. Visibilitas & notifikasi (backend-design §5.1): pelapor melihat match bila laporan lawan terverifikasi;
   admin melihat semua. Notifikasi `match` + status turunan potensi_cocok hanya setelah KEDUA laporan
   terverifikasi dan skor ≥ min_score (matches.notified mencegah dobel). Implementasikan
   recomputeReportStatus(reportId) untuk status turunan.
4. Endpoint: GET /api/reports/recommendations, GET /api/reports/{kode}/matches, GET /api/matches/{id};
   field `score` di objek Report (skor relevan bagi penonton).
5. Admin: GET /api/admin/matches, PATCH /api/admin/matches/{id} (admin*), GET /api/admin/match-config,
   PUT /api/admin/match-config (super admin; validasi bobot total 1, min 50–95, high > min) → hitung
   ulang band.
6. AiService: POST /api/ai/autofill { uploadId } → bila AI_SERVICE_URL di-set, teruskan ke layanan AI
   (timeout, validasi respons, map ke categoryId/colorCode); bila kosong tetap 200 { available:false }.
   Jangan pura-pura ada AI.

Uji: unit scoreMatch, match terbentuk saat laporan dibuat, visibilitas sebelum/sesudah verifikasi,
notifikasi hanya setelah kedua terverifikasi dan tidak dobel, ciri_khusus tidak muncul di Match,
match-config hanya super admin.

Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 4 — Klaim, chat transaksi, serah terima & QR

```
Sumber kebenaran: docs/api-contract.md §1.4, §1.5, §1.8, §1.9, §5, §6, §7 & docs/backend-design.md
§4.2–4.5, §5.3–5.4.

1. Klaim: POST /api/reports/{kode}/claims (hanya laporan found publik; proofText + ciriAnswer +
   proofUploadIds opsional purpose=claim_proof), GET /api/me/claims, GET /api/claims/{kode},
   POST /api/claims/{kode}/approve | /reject | /cancel. Field sensitif sesuai tabel §1.8
   (referenceCiriKhusus hanya verifikator & admin).
   Verifikator: penemu; admin wilayah untuk admin_titip dan saat disputed (>1 klaim terbuka).
   Paling banyak satu klaim disetujui; klaim lain DITAHAN, lalu ditolak otomatis saat serah terima
   selesai; bila klaim disetujui dibatalkan, klaim tertahan kembali ke antrian.
2. Approve → buat conversations (1-1 dengan klaim) + pesan sistem; laporan menunggu_pertemuan; inventory
   menunggu_pengambilan. Tidak ada endpoint pembuatan percakapan oleh pengguna.
3. Chat: GET /api/conversations, GET /api/conversations/{id}, GET/POST /api/conversations/{id}/messages
   (?before=, lampiran purpose=chat), POST /api/conversations/{id}/read. Polling dulu; tulis catatan cara
   pindah ke SSE/WebSocket. POST pesan ke percakapan selesai/ditutup = 409.
4. Serah terima: POST /api/conversations/{id}/handovers, GET /api/handovers/{kode},
   POST /api/handovers/{kode}/accept | /reject (opsional proposeNew), GET /api/me/handovers.
5. QR: GET /api/handovers/{kode}/qr hanya PEMILIK, token acak ≥128 bit, disimpan hash, berlaku 30 menit,
   dirotasi tiap kali dibuka. POST /api/handovers/scan oleh PENEMU atau ADMIN wilayah → 422
   invalid|expired|used|wrong_transaction, 403 bukan pihak berwenang. Sukses: serah terima, klaim, laporan
   found (+ lost tertaut) selesai, inventory sudah_diambil, pesan sistem, KUNCI hanya percakapan itu,
   klaim terbuka lain ditolak otomatis + notifikasi. POST /api/handovers/{kode}/rating (pemilik).
6. Cadangan admin: POST /api/admin/inventory/{kode}/retrieval (method admin_manual, klaim disetujui wajib).
7. Notifikasi untuk setiap langkah (claim, chat, appointment, handover).

Uji end-to-end: laporan → verifikasi → klaim → approve → chat → jadwal → accept → QR → scan → chat terkunci
(409), QR dipakai ulang/kedaluwarsa/salah pemindai, klaim ganda → disputed → hanya admin yang memutuskan,
klaim tertahan ditolak setelah serah terima, ciri khusus tidak bocor ke pengklaim.

Selesai = typecheck + build + test:api lulus. Jangan commit — tampilkan file yang berubah + saran pesan commit, lalu berhenti.
```

---

## Prompt 5 — Admin: laporan, barang titipan, inventory, akun, kategori, dashboard, analitik, log

```
Sumber kebenaran: docs/api-contract.md §9 & docs/backend-design.md §5.2, §5.4, §5.5.
Semua mutasi admin: cek canManage (wilayah lokasi_penugasan, super admin bebas) + admin_activity_logs.

1. Laporan: GET /api/admin/reports (filter type, q nama/kode, categoryId, colorCode, locationId, status,
   source, scope), GET /api/admin/reports/{kode} (versi admin), PATCH /api/admin/reports/{kode}
   (transisi divalidasi, membuka status final wajib statusReason). verify/reject sudah ada sejak Prompt 2.
2. POST /api/admin/reports dengan source = user (reporterNimNip wajib, created_by_id = admin) |
   admin_titip (SATU transaksi DB: laporan found tersimpan_lnf + inventory tersimpan + riwayat).
3. Inventory: GET/POST /api/admin/inventory, GET/PATCH /api/admin/inventory/{kode} (kondisi, pindah
   lokasi, status; sudah_diambil hanya lewat serah terima; tidak_aktif wajib alasan; overdue > 90 hari),
   GET /api/admin/inventory/{kode}/history.
4. Klaim: GET /api/admin/claims (antrian admin_titip & disputed).
5. Kategori: GET/POST/PATCH /api/admin/categories (POST/PATCH super admin; tanpa DELETE; Lainnya tidak
   bisa dinonaktifkan).
6. Akun: GET /api/admin/users, GET /api/admin/users/{id}, POST /api/admin/users/{id}/status
   (aktif|ditangguhkan|diblokir, alasan wajib selain aktif, naikkan token_version; status akun admin lain
   hanya super admin).
7. GET /api/admin/dashboard (scope mine|all), GET /api/admin/analytics (period, from/to, locationId;
   semua indikator README 6.4 dari data nyata), GET /api/admin/analytics/export → 501 sampai diimplementasi.
8. GET /api/admin/activity-logs, GET/PATCH /api/admin/flags.

Uji semua termasuk batas wilayah, lalu rapikan docs/api-contract.md agar sesuai implementasi akhir.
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
> backend sebagai `statusLabel`. Bila ada perbedaan, ikuti `backend-design.md` dan `api-contract.md`.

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
