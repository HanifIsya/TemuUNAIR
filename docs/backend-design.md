# TemuUNAIR — Desain Backend

> Status: **v1.4 — terimplementasi penuh** (keputusan 1–27, lihat §6; ekspor analitik menyusul).
> Kontrak endpoint rinci ada di [`api-contract.md`](./api-contract.md).

Sumber: `README.md` §3–8 (§8 "Claim Verification and Handover" **terpotong di repo** — alur klaim
di sini mengikuti use case "Ajukan Klaim Verifikasi" dari dokumen tugas), `lib/app/models.dart`,
`lib/app/app_state.dart`, `lib/app/seed.dart`, `lib/main.dart`, dan `lib/screens/*.dart`.

---

## 1. Prinsip desain

1. **Status:** DB menyimpan kode mesin (`snake_case`); API mengirim `status` (kode) **dan**
   `statusLabel` (label Indonesia).
2. **ID tampilan ≠ primary key.** `id BIGSERIAL` internal + kolom `kode` unik: laporan `TMU-xxxx`,
   inventory `INV-xxx`, klaim `KLM-xxxx`, serah terima `TRX-UNAIR-xxxxx`.
3. **Role dari DB/JWT, bukan dari UI.** Toggle portal di layar login hanya bisa *menolak* (403).
4. **Data sensitif terisolasi.** `ciri_khusus`, `nomor_seri`, bukti klaim (`proof_text`,
   `ciri_answer`, foto bukti) di kolom/berkas tersendiri; hanya diserialisasi untuk pemiliknya,
   verifikator, dan admin.
5. **Klaim dulu, chat kemudian.** Percakapan transaksi **baru dibuat sistem setelah klaim
   disetujui**, sehingga ciri khusus tidak bisa dipancing lewat chat.
6. **Satu proses → laporan + inventory.** Barang titipan admin dicatat lewat satu endpoint,
   satu transaksi DB.
7. **Chat lock per percakapan/transaksi** (`conversations.locked_at`).
8. **Matching = rekomendasi.** Bobot & ambang di `match_config`, dapat diubah admin.
9. **Wilayah admin:** admin boleh **melihat** semua data, tetapi hanya boleh **mengubah**
   laporan/inventory/klaim di subtree `lokasi_penugasan`-nya; `is_super_admin` melewati batas ini.
10. **Data terkontrol untuk matching:** kategori dari tabel `categories` (dikelola admin); warna dari
    daftar tetap + `lainnya` dengan teks bebas.
11. **Berkas** disimpan di `backend/storage/uploads` (bukan `public/`, karena `next start` tidak
    menyajikan berkas baru) dan disajikan route `GET /uploads/[file]`, di balik antarmuka
    `StorageDriver` (`put`, `get`, `delete`) agar bisa diganti Supabase Storage/S3.
12. **Waktu:** `timestamptz` (UTC) di DB; label tampilan diformat `Asia/Jakarta` (WIB).

---

## 2. ERD

```mermaid
erDiagram
    users {
        bigint id PK
        varchar nim_nip UK "NIM atau NIP"
        varchar password_hash "bcrypt"
        varchar name
        varchar email
        varchar phone
        varchar role "user | admin"
        boolean is_super_admin "akses ubah semua lokasi"
        bigint lokasi_penugasan_id FK "wajib bila role admin"
        varchar civitas_type "mahasiswa | dosen | tendik"
        varchar faculty
        varchar study_program
        varchar position "jabatan admin"
        varchar avatar_url
        varchar status "aktif | ditangguhkan | diblokir"
        jsonb notification_prefs
        int token_version "dinaikkan saat logout/suspend"
        timestamptz last_login_at
        timestamptz created_at
        timestamptz updated_at
    }

    locations {
        bigint id PK
        bigint parent_id FK "hierarki kampus ke gedung"
        varchar name "Perpustakaan Kampus B"
        varchar kind "kampus | gedung | titik"
        boolean is_meeting_point
        boolean is_storage
        boolean active
    }

    categories {
        bigint id PK
        varchar slug UK
        varchar name
        int sort_order
        boolean active
        timestamptz updated_at
    }

    uploads {
        bigint id PK
        varchar file_key UK "nama acak + ekstensi"
        bigint owner_id FK
        varchar purpose "report | claim_proof | chat | avatar"
        varchar visibility "public | private"
        varchar mime
        int size_bytes
        timestamptz created_at
    }

    reports {
        bigint id PK
        varchar kode UK "TMU-xxxx"
        varchar type "lost | found"
        varchar source "user | admin_titip"
        bigint reporter_id FK "pemilik laporan"
        bigint created_by_id FK "akun penginput, admin bila diinput admin"
        varchar name
        bigint category_id FK
        varchar color_code "daftar tetap atau lainnya"
        varchar color_other "teks bila lainnya"
        bigint location_id FK "wajib, penentu wilayah admin"
        varchar location_text "detail bebas"
        date occurred_date
        time occurred_time "perkiraan"
        text description "publik"
        text ciri_khusus "SENSITIF"
        varchar nomor_seri "SENSITIF"
        text additional_info
        varchar condition "baik | rusak_ringan | rusak_berat"
        varchar image_url
        varchar status
        text admin_notes
        varchar depositor_name
        varchar depositor_nim_nip
        varchar depositor_phone
        text reject_reason
        timestamptz verified_at
        bigint verified_by_id FK
        timestamptz created_at
        timestamptz updated_at
    }

    report_status_history {
        bigint id PK
        bigint report_id FK
        varchar from_status
        varchar to_status
        bigint changed_by_id FK "null bila sistem"
        text reason
        timestamptz created_at
    }

    inventory_items {
        bigint id PK
        varchar kode UK "INV-xxx"
        bigint report_id FK,UK "1-1 dengan laporan found"
        bigint location_id FK "tempat simpan, penentu wilayah"
        varchar room
        varchar cabinet "lemari atau rak"
        varchar storage_code
        varchar condition
        varchar status
        timestamptz received_at
        bigint received_by_id FK
        timestamptz created_at
        timestamptz updated_at
    }

    inventory_history {
        bigint id PK
        bigint inventory_item_id FK
        varchar action "diterima | pindah_lokasi | ubah_kondisi | ubah_status | diambil"
        jsonb before
        jsonb after
        bigint changed_by_id FK
        text note
        timestamptz created_at
    }

    matches {
        bigint id PK
        bigint lost_report_id FK
        bigint found_report_id FK
        smallint score "0-100"
        jsonb components
        jsonb matched_attributes
        jsonb different_attributes
        varchar band "tinggi | tinjau | rendah"
        varchar status "baru | ditinjau | diabaikan"
        boolean notified
        varchar algorithm_version
        timestamptz computed_at
    }

    match_config {
        smallint id PK "selalu 1"
        smallint min_score
        smallint high_score
        numeric w_semantic
        numeric w_attribute
        numeric w_visual
        numeric w_location
        numeric w_time
        int date_window_days
        bigint updated_by_id FK
        timestamptz updated_at
    }

    claims {
        bigint id PK
        varchar kode UK "KLM-xxxx"
        bigint found_report_id FK "barang yang diklaim"
        bigint lost_report_id FK "laporan hilang pengklaim, opsional"
        bigint claimant_id FK "calon pemilik"
        bigint holder_id FK "penemu atau admin pemegang barang"
        bigint match_id FK "opsional"
        text proof_text "bukti kepemilikan, SENSITIF"
        text ciri_answer "jawaban ciri khusus, SENSITIF"
        jsonb proof_upload_ids "foto opsional, private"
        varchar status
        boolean disputed "lebih dari 1 klaim terbuka"
        bigint reviewed_by_id FK
        text review_note
        timestamptz reviewed_at
        timestamptz created_at
        timestamptz updated_at
    }

    conversations {
        bigint id PK
        bigint claim_id FK,UK "selalu ada, 1-1 dengan klaim disetujui"
        bigint report_id FK "laporan found"
        bigint claimant_id FK
        bigint holder_id FK
        varchar status "aktif | menunggu_jadwal | terjadwal | selesai | ditutup"
        timestamptz locked_at
        timestamptz last_message_at
        timestamptz created_at
    }

    conversation_reads {
        bigint conversation_id PK,FK
        bigint user_id PK,FK
        bigint last_read_message_id
    }

    messages {
        bigint id PK
        bigint conversation_id FK
        bigint sender_id FK "null untuk pesan sistem"
        varchar kind "text | image | system"
        text body
        bigint upload_id FK
        timestamptz created_at
    }

    handovers {
        bigint id PK
        varchar kode UK "TRX-UNAIR-xxxxx"
        bigint claim_id FK
        bigint conversation_id FK
        bigint report_id FK
        bigint inventory_item_id FK
        bigint owner_id FK "pemilik, menunjukkan QR"
        bigint holder_id FK "penemu atau admin, memindai"
        bigint proposed_by_id FK
        timestamptz scheduled_at
        bigint meeting_location_id FK
        text note
        varchar status
        varchar method "qr | admin_manual"
        varchar qr_token_hash "sha256, sekali pakai"
        timestamptz qr_expires_at
        bigint verified_by_id FK "akun yang memindai"
        timestamptz completed_at
        smallint rating "1-5 dari pemilik"
        text rating_comment
        timestamptz created_at
        timestamptz updated_at
    }

    notifications {
        bigint id PK
        bigint user_id FK
        varchar type "match | chat | appointment | report | claim | handover | system"
        varchar title
        text body
        jsonb link
        timestamptz read_at
        timestamptz created_at
    }

    saved_items {
        bigint user_id PK,FK
        bigint report_id PK,FK
        timestamptz created_at
    }

    content_flags {
        bigint id PK
        bigint report_id FK
        bigint reporter_id FK
        text reason
        varchar status "baru | ditinjau | ditolak"
        timestamptz created_at
    }

    admin_activity_logs {
        bigint id PK
        bigint admin_id FK
        varchar action
        varchar entity_type
        varchar entity_ref
        text description
        jsonb metadata
        timestamptz created_at
    }

    locations |o--o{ locations : "induk"
    locations ||--o{ users : "lokasi penugasan admin"
    users ||--o{ reports : "melapor"
    categories ||--o{ reports : "mengelompokkan"
    locations ||--o{ reports : "lokasi kejadian"
    reports ||--o{ report_status_history : "riwayat"
    reports ||--o| inventory_items : "barang fisik"
    locations ||--o{ inventory_items : "disimpan di"
    inventory_items ||--o{ inventory_history : "riwayat"
    reports ||--o{ matches : "sebagai lost"
    reports ||--o{ matches : "sebagai found"
    reports ||--o{ claims : "diklaim"
    users ||--o{ claims : "mengajukan"
    matches |o--o{ claims : "dasar klaim"
    claims ||--o| conversations : "membuka chat saat disetujui"
    conversations ||--o{ messages : "berisi"
    conversations ||--o{ conversation_reads : "status baca"
    claims ||--o{ handovers : "realisasi"
    conversations |o--o{ handovers : "dijadwalkan di"
    inventory_items |o--o{ handovers : "pengambilan"
    users ||--o{ uploads : "mengunggah"
    users ||--o{ notifications : "menerima"
    users ||--o{ saved_items : "menyimpan"
    reports ||--o{ saved_items : "disimpan"
    reports ||--o{ content_flags : "dilaporkan"
    users ||--o{ admin_activity_logs : "melakukan"
```

### Catatan tabel

| Tabel | Catatan penting |
|---|---|
| `users` | Tidak ada registrasi publik. `lokasi_penugasan_id` wajib untuk admin (CHECK). `is_super_admin` hanya bermakna bila `role='admin'`. |
| `locations` | Hierarki `kampus → gedung/fakultas → titik`. Wilayah admin = node `lokasi_penugasan_id` + semua turunannya. Juga sumber dropdown lokasi, titik temu (`is_meeting_point`), dan tempat simpan (`is_storage`). |
| `categories` | Seed: Elektronik, Dokumen, Aksesori, Botol minum, Tas, Dompet, Kunci, Lainnya (menyatukan variasi FE `Aksesoris`→Aksesori, `Botol`→Botol minum). Dikelola admin; kategori dinonaktifkan, bukan dihapus. |
| `uploads` | `public` (foto laporan, avatar) disajikan tanpa auth dengan nama acak. `private` (bukti klaim, lampiran chat) butuh Bearer + cek akses. Lihat api-contract §3. |
| `reports` | `source='admin_titip'` → wajib `type='found'` dan punya `inventory_items`. Laporan yang diinput admin atas nama pengguna: `source='user'`, `reporter_id` = pengguna, `created_by_id` = admin. `location_id` wajib (penentu wilayah admin). Warna: `color_code` ∈ daftar §4.7; `color_other` wajib bila `lainnya`. Kolom `text_embedding`/`image_embedding`/`embedding_model`/`embedded_at` (migrasi 0002) diisi layanan AI bila tersedia; sumber teks hanya nama + deskripsi. |
| `inventory_items` | Wilayah ditentukan `location_id` tempat simpan. `storage` di FE (`"Kampus B • Rak B-12"`) dibentuk dari nama lokasi + rak/kode. |
| `matches` | Unik per (`lost_report_id`, `found_report_id`). Komponen yang belum tersedia (mis. `visual`) bernilai `null` dan bobotnya dinormalisasi ulang; `components.semanticMethod` = `lexical`/`embedding`. Pasangan skor < 40 tidak disimpan. Saat dihitung ulang, `status` (keputusan admin) dan `notified` dipertahankan; pasangan yang tidak relevan lagi dihapus bila masih `baru`. Match dengan laporan final ditandai `diabaikan`. Rumus komponen: api-contract §1.7. |
| `claims` | Hanya untuk laporan **found**. Satu klaim terbuka per pengklaim per laporan (partial unique index). `holder_id` = `reporter_id` laporan, atau admin wilayah untuk `admin_titip`. |
| `conversations` | Dibuat **otomatis** saat klaim `disetujui`; 1-1 dengan klaim. Tidak ada endpoint pembuatan percakapan oleh pengguna. |
| `handovers` | Pemilik (`owner_id`) menampilkan QR; penemu/admin (`holder_id` atau admin wilayah) memindai. Token ≥128 bit sekali pakai; DB hanya menyimpan hash. `method='admin_manual'` = cadangan pencatatan manual di kantor L&F. |

---

## 3. Pemetaan layar Flutter → endpoint

Route dari `lib/main.dart` + target `state.go(...)` di `lib/screens/*.dart`. Prefix `/api` dihilangkan.
Route bertanda 🆕 belum ada di FE dan perlu ditambahkan pada fase integrasi (lihat §7).

### 3.1 Publik

| Route | Widget | Data tampil / input | Endpoint |
|---|---|---|---|
| `splash` | `SplashScreen` | Cek sesi tersimpan | `GET /auth/me` (bila ada token) |
| `login` | `LoginScreen` | NIM/NIP, kata sandi, ingat saya, toggle portal | `POST /auth/login` |

### 3.2 User

| Route | Widget | Data tampil / input | Endpoint |
|---|---|---|---|
| `home` | `UserHome` | Sapaan, badge notifikasi, rekomendasi, baru dilaporkan, kategori | `GET /me`, `GET /notifications/unread-count`, `GET /reports/recommendations`, `GET /reports?sort=recent`, `GET /meta` |
| `search`, `search:<q>` | `SearchPage` | Query, filter jenis/kategori/warna/lokasi/tanggal, sort, hasil + skor | `GET /reports/search?...` (pencocokan deskripsi, §5.1.1), `GET /reports?...` (feed/filter), `GET /meta`. Pencarian terbaru disimpan lokal di perangkat. |
| `my-reports` | `MyReports` | Statistik, tab Semua/Hilang/Ditemukan, edit, batalkan | `GET /me/reports`, `GET /me/summary`, `POST /reports/{kode}/cancel` |
| `my-lost`, `my-found` | `GenericUserPage` | Laporan sendiri per jenis | `GET /me/reports?type=` |
| `report` | `ReportChoice` | Pilih jenis | — |
| `report-lost`, `report-found` | `ReportForm` | Foto dari kamera atau galeri (opsional untuk hilang, wajib untuk temuan), nama, kategori, warna (saran lokal bila AI tidak memberikan warna), kondisi, lokasi, tanggal, waktu, deskripsi, ciri khusus | `POST /uploads`, `POST /ai/autofill`, `POST /reports`, `PATCH /reports/{kode}` |
| `report-success` | `_ReportSuccess` | Status awal | (respons `POST /reports`) |
| `item:<id>` | `ItemDetail` | Detail publik (tanpa ciri khusus), skor, simpan, laporkan. Tombol **"Ajukan Verifikasi Kepemilikan"** (found) menggantikan "Hubungi pelapor"; pada laporan lost milik orang lain: **"Saya menemukan barang ini"** → `report-found` terisi awal | `GET /reports/{kode}`, `PUT/DELETE /me/saved/{kode}` |
| 🆕 `claim:<kode>` | form klaim | Pilih laporan hilang sendiri (opsional), bukti kepemilikan, jawaban ciri khusus, foto opsional | `GET /me/reports?type=lost`, `POST /uploads` (`purpose=claim_proof`), `POST /reports/{kode}/claims` |
| 🆕 `claims` / `claim-detail:<kode>` | daftar & detail klaim | Status klaim saya (sebagai pengklaim / penemu) | `GET /me/claims`, `GET /claims/{kode}`, `POST /claims/{kode}/cancel` |
| 🆕 `claim-review:<kode>` | tinjau klaim (penemu) | Bandingkan jawaban pengklaim dengan ciri khusus laporan; setujui/tolak | `GET /claims/{kode}`, `POST /claims/{kode}/approve`, `POST /claims/{kode}/reject` |
| `report-suspicious` | `_ReportSuspicious` | Alasan | `POST /reports/{kode}/flags` |
| `saved` | `GenericUserPage` | Barang disimpan | `GET /me/saved` |
| `transactions` | `GenericUserPage` | Riwayat verifikasi & serah terima | `GET /me/claims`, `GET /me/handovers` |
| `handovers` | `GenericUserPage` | Barang yang berhasil dikembalikan | `GET /me/handovers?status=selesai` |
| `chat` | `ChatList` | Percakapan transaksi (hanya dari klaim disetujui) | `GET /conversations` |
| `chat-room:<id>` | `ChatRoom` | Konteks barang, status, pesan, lampiran, banner terkunci | `GET /conversations/{id}`, `GET/POST /conversations/{id}/messages`, `POST /conversations/{id}/read`, `POST /uploads` (`purpose=chat`) |
| `chat-empty` | `_SimplePage` | Empty state; tombol "Mulai chat" diganti ajakan ke pencarian/klaim | `GET /conversations` |
| `appointment` | `AppointmentFlow` | Tanggal, waktu, titik temu, catatan | `GET /meta`, `POST /conversations/{id}/handovers` |
| `appointment-confirm` | `AppointmentConfirm` | Usulan "Menunggu Konfirmasi" | `GET /handovers/{kode}`, `POST /handovers/{kode}/accept`/`reject` |
| `qr-code` | `QRPage` | **Pemilik** menampilkan QR: kode TRX, barang, berlaku hingga | `GET /handovers/{kode}/qr` |
| `qr-scanner` | `ScannerScreen` | **Penemu** memindai QR pemilik | `POST /handovers/scan` |
| `qr-error` | `_QrError` | QR tidak valid/kedaluwarsa/terpakai | (422 dari `POST /handovers/scan`) |
| `handover-complete` | `HandoverComplete` | Referensi TRX, rating (pemilik) | `GET /handovers/{kode}`, `POST /handovers/{kode}/rating` |
| `notifications` | `NotificationsScreen` | Filter, tandai dibaca | `GET /notifications`, `POST /notifications/{id}/read`, `POST /notifications/read-all` |
| `profile` | `ProfileScreen` | Identitas, statistik | `GET /me`, `GET /me/summary` |
| `edit-profile` | `GenericUserPage` | Email, telepon, avatar (nama hanya-baca) | `PATCH /me` |
| `settings` | `GenericUserPage` | Preferensi notifikasi | `PATCH /me/settings` |
| `help`, `help-detail`, `privacy`, `about` | `GenericUserPage` | Statis | — |
| `session-expired` | `_SessionExpired` | — | Dipicu respons **401** |
| `logout` | `_LogoutPage` | Konfirmasi | `POST /auth/logout` |

### 3.3 Admin

| Route | Widget | Data tampil / input | Endpoint |
|---|---|---|---|
| `admin-dashboard` | `AdminDashboard` | Ringkasan wilayah tugas, klaim menunggu (termasuk sengketa), deposit baru | `GET /admin/dashboard` |
| `admin-tools` | `AdminTools` | Jumlah per tool, ambang matching | `GET /admin/dashboard` (`tools`) |
| `admin-reports`, `admin-lost`, `admin-found` | `AdminReports` | Semua laporan (lihat lintas lokasi), filter, label sumber | `GET /admin/reports` |
| `admin-create-report` | `AdminCreateReport` | Jenis, sumber, foto, data barang, ciri khusus (terpisah), catatan, penyimpanan, kondisi | `POST /uploads`, `POST /admin/reports` |
| `admin-report:<id>` | `AdminReportDetail` | Detail lengkap; tombol aksi hanya bila `canManage` | `GET /admin/reports/{kode}`, `POST .../verify`, `POST .../reject`, `GET /reports/{kode}/history`, `GET /reports/{kode}/matches`, `GET /admin/claims?reportId=` |
| `admin-edit-report:<id>` | `AdminEditReport` | Nama, status, lokasi, deskripsi, catatan | `PATCH /admin/reports/{kode}` |
| `admin-inventory`, `admin-incoming` | `AdminInventory` | Inventaris, barang masuk | `GET /admin/inventory` |
| `admin-item:<id>` | `AdminItemDetail` | Status, kondisi, lokasi simpan | `GET/PATCH /admin/inventory/{kode}`, `GET .../history` |
| `admin-register` | `AdminForm` | Registrasi barang fisik | `POST /admin/reports` (`source=admin_titip`); laporan found pengguna yang dibawa ke kantor: `POST /admin/inventory` |
| `admin-retrieval` | `AdminForm(retrieval)` | Utama: pindai QR pemilik. Cadangan: kode transaksi, NIM/NIP pengambil, verifikasi identitas | `POST /handovers/scan`; cadangan `POST /admin/inventory/{kode}/retrieval` |
| 🆕 `admin-claims` / `admin-claim:<kode>` | antrian klaim | Klaim barang titipan & sengketa di wilayahnya | `GET /admin/claims`, `GET /claims/{kode}`, `POST /claims/{kode}/approve`/`reject` |
| 🆕 `admin-categories` | kelola kategori | Tambah/ubah/nonaktifkan | `GET/POST /admin/categories`, `PATCH /admin/categories/{id}` |
| `admin-users` | `AdminUsers` | Cari, status akun | `GET /admin/users` |
| `admin-user:<id>` | `AdminUserDetail` | Detail, tangguhkan/aktifkan | `GET /admin/users/{id}`, `POST /admin/users/{id}/status` |
| `admin-analytics`, `admin-statistics` | `AdminAnalytics` | Periode, indikator, ekspor | `GET /admin/analytics`, `GET /admin/analytics/export` |
| `admin-matching` | `MatchingConfig` | Ambang minimum | `GET/PUT /admin/match-config` |
| (dashboard: matching perlu ditinjau) | — | Match per band | `GET /admin/matches`, `PATCH /admin/matches/{id}` |
| `admin-profile`, `admin-more` | `AdminMore` | Nama, NIP, jabatan, lokasi penugasan | `GET /me`, `PATCH /me` |
| `admin-logs` | `AdminMore` | Log aktivitas | `GET /admin/activity-logs` |
| `admin-settings` | `AdminMore` | Preferensi notifikasi | `PATCH /me/settings` |
| `admin-logout` | `_LogoutPage` | Konfirmasi | `POST /auth/logout` |

---

## 4. Daftar status

**Label (API)** = `statusLabel`, mengikuti README §5.3 / §5.5 / §6.2. **Nilai FE saat ini** = string di
`seed.dart`/layar yang harus diganti saat integrasi.

### 4.1 Laporan (`reports.status`)

| Kode | Label (API) | Nilai FE saat ini | Kapan |
|---|---|---|---|
| `menunggu_verifikasi` | Menunggu Verifikasi | `Menunggu verifikasi` | Laporan pengguna baru (matching sudah berjalan, lihat §5.1) |
| `aktif` | Aktif | `Aktif`, `Terverifikasi` (lost) | Laporan **hilang** terverifikasi |
| `menunggu_klaim` | Menunggu Klaim | `Terverifikasi` (found) | Laporan **temuan** pengguna terverifikasi |
| `tersimpan_lnf` | Tersimpan di Lost & Found | `Tersimpan di Lost & Found` | Laporan `admin_titip` (README §6.2 langkah 8) |
| `potensi_cocok` | Menemukan Potensi Kecocokan | `Matched` | Ada match ≥ `min_score`, belum ada klaim terbuka |
| `proses_verifikasi` | Dalam Proses Verifikasi | `In Progress` | Ada klaim `menunggu_verifikasi` |
| `menunggu_pertemuan` | Menunggu Pertemuan | — | Klaim disetujui, jadwal belum disepakati |
| `terjadwal` | Terjadwal | — | Serah terima `terjadwal` |
| `selesai` | Selesai | `Resolved` | Serah terima tervalidasi |
| `ditolak` | Ditolak | `Ditolak`, `Rejected` | Admin menolak (wajib alasan) |
| `dibatalkan` | Dibatalkan | `Cancelled` | Pelapor membatalkan |

Aturan:
- `aktif`/`menunggu_klaim`/`tersimpan_lnf` … `terjadwal` adalah **status turunan**, dihitung ulang oleh
  `recomputeReportStatus(reportId)` setiap ada perubahan match/klaim/serah terima, dengan prioritas:
  klaim `selesai` → `selesai`; klaim `disetujui` → `terjadwal` (ada serah terima terjadwal) / `menunggu_pertemuan`;
  klaim `menunggu_verifikasi` → `proses_verifikasi`; match ≥ minScore → `potensi_cocok`; selain itu status dasar.
  Klaim "melibatkan" laporan bila `found_report_id` atau `lost_report_id`-nya laporan itu.
- Laporan **lost** pengklaim (bila ditautkan di klaim) mengikuti status laporan found-nya mulai
  `proses_verifikasi` dan ikut `selesai` saat serah terima selesai.
- `selesai`, `ditolak`, `dibatalkan` final; hanya admin wilayah yang bisa membuka kembali (wajib alasan).
- Pelapor boleh mengedit di `menunggu_verifikasi`, `aktif`, `menunggu_klaim`, `potensi_cocok`;
  membatalkan sebelum `menunggu_pertemuan`.
- `menunggu_verifikasi` / `ditolak` / `dibatalkan` tidak muncul di pencarian publik.
- `Siap diambil` di dropdown `AdminEditReport` adalah status inventory; dikeluarkan dari daftar laporan.

### 4.2 Klaim (`claims.status`)

| Kode | Label (API) | Kapan |
|---|---|---|
| `menunggu_verifikasi` | Menunggu Verifikasi | Klaim diajukan |
| `disetujui` | Disetujui | Verifikator menerima bukti → percakapan transaksi dibuat |
| `ditolak` | Ditolak | Bukti tidak cocok (wajib catatan), atau otomatis saat barang diserahkan ke pengklaim lain |
| `dibatalkan` | Dibatalkan | Pengklaim membatalkan, atau laporan dibatalkan/ditolak |
| `selesai` | Selesai | Serah terima klaim ini selesai |

**Verifikator:**

| Kondisi | Yang memverifikasi |
|---|---|
| Laporan `source='user'`, hanya 1 klaim terbuka | Penemu (`holder_id`) |
| Laporan `source='admin_titip'` | Admin wilayah lokasi simpan (atau super admin) |
| Sengketa: >1 klaim `menunggu_verifikasi` pada laporan yang sama | Admin wilayah lokasi laporan; semua klaim terbuka ditandai `disputed=true` dan penemu kehilangan hak setuju/tolak (tetap bisa melihat) |

**Aturan antarklaim:** paling banyak **satu** klaim `disetujui` per laporan. Selama ada klaim
disetujui, klaim baru ditolak dengan 409 dan klaim terbuka lain ditahan. Saat serah terima selesai,
klaim terbuka lain → `ditolak` otomatis ("Barang telah diserahkan kepada pemilik terverifikasi").
Bila klaim yang disetujui dibatalkan, klaim tertahan kembali ke antrian verifikator.

### 4.3 Serah terima (`handovers.status`)

| Kode | Label (API) | Nilai FE saat ini | Kapan |
|---|---|---|---|
| `menunggu_konfirmasi` | Menunggu Konfirmasi | `MENUNGGU KONFIRMASI` | Jadwal diusulkan |
| `terjadwal` | Terjadwal | `JADWAL DISETUJUI` | Pihak lain menyetujui; pemilik bisa membuka QR |
| `selesai` | Selesai | `VERIFIKASI BERHASIL` | QR pemilik dipindai penemu/admin, atau dicatat manual oleh admin |
| `dibatalkan` | Dibatalkan | — | Ditolak/dibatalkan/diganti usulan baru |
| `kedaluwarsa` | Kedaluwarsa | `QR … kedaluwarsa` | **Lazy:** `terjadwal` lewat jadwal + 24 jam tanpa pindai, atau `menunggu_konfirmasi` yang jadwalnya sudah lewat — dievaluasi saat endpoint serah terima/percakapan dipanggil |

Catatan: QR punya masa berlaku sendiri (30 menit sejak dibuka, token dirotasi tiap dibuka) — QR kedaluwarsa tidak
mengubah status serah terima; pemilik cukup membuka QR lagi.

### 4.4 Inventory (`inventory_items.status`) — README §6.2.B

| Kode | Label (API) | Nilai FE saat ini | Kapan |
|---|---|---|---|
| `tersimpan` | Tersimpan | `Tersimpan` | Barang diterima kantor L&F |
| `menunggu_pengambilan` | Menunggu Pengambilan | `Siap diambil` | Klaim disetujui, belum dijadwalkan |
| `dijadwalkan_diambil` | Dijadwalkan untuk Diambil | — | Serah terima `terjadwal` |
| `sudah_diambil` | Sudah Diambil | `Sudah diserahkan` | Otomatis saat serah terima selesai |
| `selesai` | Selesai | `Selesai` | Admin menutup arsip |
| `tidak_aktif` | Tidak Aktif | — | Dikeluarkan (dimusnahkan/didonasikan) setelah masa simpan, wajib alasan. Barang `tersimpan` > 90 hari ditandai `overdue` |

**Perubahan status inventory manual (admin):** hanya `selesai` (dari `sudah_diambil`) dan `tidak_aktif` (dari
`tersimpan`, alasan wajib; laporan terkait ikut `dibatalkan` dan klaim terbuka ditutup). `menunggu_pengambilan`,
`dijadwalkan_diambil`, `sudah_diambil` diatur alur klaim/serah terima. Barang yang baru dicatat dari laporan
pengguna (`POST /admin/inventory`) langsung mengikuti tahap klaimnya (tersimpan / menunggu / dijadwalkan).

### 4.5 Percakapan (`conversations.status`) — README §5.5

| Kode | Label (API) | Nilai FE saat ini | Kapan |
|---|---|---|---|
| `aktif` | Aktif | `Aktif` | Dibuat saat klaim disetujui |
| `menunggu_jadwal` | Menunggu Jadwal | `Menunggu Jadwal` | Ada serah terima `menunggu_konfirmasi` |
| `terjadwal` | Terjadwal | `Terjadwal` | Serah terima `terjadwal` |
| `selesai` | Selesai | `Selesai` | Serah terima percakapan ini selesai → `locked_at` diisi |
| `ditutup` | Ditutup | — | Tambahan: klaim dibatalkan setelah disetujui → read-only tanpa transaksi selesai |

### 4.6 Status lain

| Entitas | Kode → Label |
|---|---|
| Akun | `aktif` → Aktif · `ditangguhkan` → Ditangguhkan (FE `Suspended`) · `diblokir` → Diblokir |
| Match | `baru` → Baru · `ditinjau` → Ditinjau · `diabaikan` → Diabaikan |
| Band match | `tinggi` → Potensi kecocokan tinggi · `tinjau` → Perlu ditinjau · `rendah` → Kecocokan rendah |
| Kondisi | `baik` → Baik · `rusak_ringan` → Rusak ringan · `rusak_berat` → Rusak berat |
| Sumber | `user` → Dilaporkan Pengguna · `admin_titip` → Dititipkan Langsung ke Admin |

### 4.7 Warna (daftar tetap)

`hitam` Hitam · `putih` Putih · `abu_abu` Abu-abu · `silver` Silver · `biru` Biru · `navy` Navy ·
`merah` Merah · `hijau` Hijau · `kuning` Kuning · `cokelat` Cokelat · `pink` Pink · `ungu` Ungu ·
`oranye` Oranye · `lainnya` Lainnya (wajib `colorOther`).

---

## 5. Alur kunci

### 5.1 Laporan pengguna & matching
1. `POST /reports` → laporan `menunggu_verifikasi`; **matching langsung dijalankan** terhadap laporan
   berlawanan jenis yang belum final (termasuk yang masih `menunggu_verifikasi`).
2. **Visibilitas match** (tabel `matches`):
   - Admin melihat semua match.
   - Pelapor sisi A melihat match bila laporan sisi B sudah terverifikasi (status publik), **meskipun
     laporan A sendiri masih `menunggu_verifikasi`** — pelapor tidak perlu menunggu admin untuk melihat
     kecocokan. Match dengan laporan yang belum terverifikasi tidak pernah diperlihatkan ke pihak lawan.
3. **Notifikasi** `match` (dan status turunan `potensi_cocok`) baru diberikan setelah **kedua** laporan
   terverifikasi dan skor ≥ `min_score`: dikirim ke kedua pelapor saat laporan kedua diverifikasi
   (`matches.notified = true` mencegah notifikasi ganda).
4. Admin wilayah `verify` → `aktif` (lost) / `menunggu_klaim` (found), lalu langkah 3 dievaluasi.
5. **Kapan dihitung:** hook `onReportChanged` setelah laporan dibuat, diubah, diverifikasi, ditolak, atau dibatalkan
   (di luar transaksi request; error hanya di-log, tidak menggagalkan request). Kandidat: laporan lawan jenis yang
   belum final, pelapor berbeda, tanggal dalam jendela (temuan paling lambat 1 hari sebelum kehilangan s.d.
   `dateWindowDays` sesudahnya). Proses diserialkan dengan advisory lock agar notifikasi tidak ganda.
   Ubah `match_config` → semua match dihitung ulang (juga `npm run matches:recompute`).
6. **Status turunan** (`recomputeReportStatus`, hanya untuk status aktif/menunggu_klaim/tersimpan_lnf/potensi_cocok/
   proses_verifikasi): klaim `menunggu_verifikasi` → `proses_verifikasi`; match ≥ `minScore` (tidak diabaikan) dengan
   laporan lawan terverifikasi → `potensi_cocok`; selain itu status dasar (lost `aktif`, found `menunggu_klaim`,
   titipan `tersimpan_lnf`). Perubahan dicatat di riwayat dengan `changed_by` kosong ("Sistem").
7. **Layanan AI** (opsional, `AI_SERVICE_URL`): embedding teks & foto diminta saat laporan dibuat/diubah; gagal/timeout
   5 detik → tetap leksikal & `visual = null`. Kontrak: api-contract §10.

### 5.1.1 Pencarian barang (deskripsi bebas & foto referensi)

Dua cara mencari barang. Keduanya hanya memakai data **publik** (nama, deskripsi, kategori, warna,
lokasi) — `ciri_khusus`/`nomor_seri` tidak pernah jadi input maupun hasil.

1. **Deskripsi bebas — TF-IDF leksikal** (`GET /reports/search?q=…`, `src/lib/matching/search.ts`).
   Kueri dipecah menjadi token kanonik (stopword ID/EN dibuang, sinonim ID↔EN + frasa dinormalkan:
   `wallet`↔`dompet`, `kartu tanda mahasiswa`↔`ktm`), lalu setiap laporan publik dinilai TF-IDF:
   token yang jarang muncul di korpus berbobot lebih besar; frasa utuh pada nama+deskripsi dapat bonus
   kecil. Hasil diurutkan menurut relevansi (`searchScore` 0–100) atau terbaru (`sort=recent`).
   Deterministik & offline — tanpa layanan AI (embedding AI tetap dipakai untuk pencocokan laporan
   hilang ↔ temuan, `score.semantic`). Peringkat dihitung atas **seluruh** laporan yang cocok:
    tahap 1 mengambil kolom ringan (tanpa embedding), tahap 2 mengambil baris lengkap hanya
    untuk halaman yang diminta, sehingga paginasi konsisten dan memori tetap kecil.
    Hasil berskor tampilan 0 dan hasil yang hanya cocok warna (untuk kueri berisi token non-warna)
    dibuang sebelum `total`, sorting terbaru, dan paginasi. Kueri warna saja masih valid.
    Kamus mencakup USB drive/flashdisk, papan ketik/keyboard, komputer jinjing/laptop, helm,
    buku tulis, handbag, stuffed toy. Fallback satu edit/transposisi hanya untuk kosakata barang
    yang tidak ambigu dan hanya dipakai bila hasil exact kosong; token dokumen/matching tidak dikoreksi.
2. **Foto referensi — YOLO + CLIP** (`POST /ai/search-by-photo`). Penemu mengunggah foto referensi
   (`purpose=report`, publik agar bisa diunduh layanan AI); layanan AI memcrop objek dengan YOLO dan
   mendeteksi isi/atribut dengan CLIP; hasilnya disusun menjadi deskripsi (field `description` dari
   layanan, atau dirakit dari `name`+`color`+`attributes`), lalu deskripsi itu dipakai sebagai kueri
   pencarian (#1). Tanpa `AI_SERVICE_URL` / layanan gagal / timeout → `available:false` (tidak pernah
    berpura-pura). Hasil tetap hanya rekomendasi, bukan bukti kepemilikan.
    Respons nonaktif/gagal/abstain menyertakan `reason` (`disabled`/`unavailable`/`uncertain`) dan
    pesan alternatif manual. Ambang item/warna default 0,5, prompt warna spesifik objek, crop hanya
    kelas barang dengan confidence ≥0,35 dan area ≥4%; angka ini guard, belum kalibrasi data kampus.
    Warna otomatis default **nonaktif** (`AI_SUGGEST_COLOR=false`); trial ambang/prompt baru masih hanya
    3/6 saran benar. Warna manual lebih aman sampai tersedia validasi independen.

Pengerasan produksi (Desember 2026):
- `AI_REQUIRED=true` pada template deployment; URL/token kosong atau token pendek membuat predeploy gagal,
  tidak lagi menonaktifkan fitur diam-diam. `npm run ai:check` memverifikasi health, token dan inferensi teks.
- AI `/health` mengembalikan 503 bila model belum siap; satu inference per proses, overload ditolak 503
  sebelum mengunduh foto. Backend menolak redirect AI dan tetap mendukung operasi manual saat AI gagal.
- Mesin `rule-v2`: visual hanya bila model sama, kategori sama dan deskripsi ≥0,5. Model berbeda memakai
  fallback leksikal. Embedding stale dibuang saat update; penulisan vektor memakai kondisi snapshot input.
- Log `report_search` (total/zero-result/latensi) dan `ai_request` (outcome/latensi) tidak berisi teks kueri,
  token, atau URL foto. Click-through/koreksi pengguna belum dikumpulkan.
- `render.yaml` tetap **gratis** untuk backend/DB Render, tanpa persistent disk/predeploy berbayar.
  `STORAGE_DRIVER=vps` memakai endpoint `/files/{key}` berautentikasi di VPS yang sudah ada; unggahan
  dipersistenkan pada volume host `/opt/temuunair-ai/uploads`. Otorisasi public/private tetap pada backend.
  Startup menjalankan validasi konfigurasi dan migrasi tanpa seed akun demo. Database Free berakhir 5 Januari 2027.
  Prosedur dan gate rilis: [`PRODUCTION-READINESS.md`](./PRODUCTION-READINESS.md).

`GET /reports?q=` tetap dipertahankan sebagai pencarian substring persis (feed/filter cepat);
halaman pencarian memakai `GET /reports/search`.

### 5.2 Barang titipan admin (README §6.2)
`POST /admin/reports {type:'found', source:'admin_titip', storage:{…}}` → satu transaksi DB:
`reports` (`tersimpan_lnf`, langsung terverifikasi) + `inventory_items` (`tersimpan`) +
`inventory_history(diterima)` + `report_status_history` + `admin_activity_logs`.
Lokasi simpan harus di wilayah admin (kecuali super admin).

### 5.3 Klaim → chat → serah terima → kunci
1. Di `item:<kode>` (found), pengguna menekan **Ajukan Verifikasi Kepemilikan** →
   `POST /reports/{kode}/claims {proofText, ciriAnswer, proofUploadIds?, lostReportId?}`.
   Laporan → `proses_verifikasi`; notifikasi `claim` ke verifikator. Bila kini ada >1 klaim terbuka →
   semua `disputed=true`, verifikator berpindah ke admin.
2. Verifikator membandingkan `ciriAnswer` dengan `reports.ciri_khusus` (hanya verifikator yang melihat
   keduanya) → `approve` atau `reject`.
3. `approve` → klaim `disetujui`; sistem membuat `conversations` (pengklaim ↔ holder; untuk
   `admin_titip` holder = admin yang menyetujui) + pesan sistem pembuka; laporan `menunggu_pertemuan`;
   inventory `menunggu_pengambilan`.
4. Salah satu pihak "Ajukan serah terima" → `POST /conversations/{id}/handovers` →
   `menunggu_konfirmasi`; percakapan `menunggu_jadwal`.
5. Pihak lain `accept` → `terjadwal` (laporan, percakapan; inventory `dijadwalkan_diambil`).
6. Saat bertemu, **pemilik** membuka `GET /handovers/{kode}/qr`; **penemu atau admin wilayah**
   memindai → `POST /handovers/scan`.
7. Validasi: hash token cocok, belum dipakai, belum kedaluwarsa, pemindai = `holder_id` atau admin
   wilayah. Sukses → serah terima `selesai`, klaim `selesai`, laporan found (+ lost tertaut) `selesai`,
   inventory `sudah_diambil`, **hanya percakapan ini** `selesai` + `locked_at` + pesan sistem; klaim
   terbuka lain → `ditolak` otomatis + notifikasi.

**Penguncian & konkurensi.** Semua transaksi klaim/serah terima mengunci baris dengan urutan tetap:
laporan (found + lost tertaut, `SELECT … FOR UPDATE` urut id menaik) → klaim → serah terima. Mesin matching juga
mengunci laporan urut id. Dengan begitu dua approve bersamaan pada satu laporan diserialkan (yang kedua 409) dan dua
pindai QR bersamaan diserialkan (yang kedua 422 `used`) tanpa deadlock. Matching untuk laporan yang menjadi
`selesai` dijalankan setelah commit (hook) agar match-nya ditandai `diabaikan`.

**Notifikasi chat** digabung: paling banyak satu notifikasi `chat` belum dibaca per percakapan per penerima
(diperbarui ke pesan terbaru); `POST /conversations/{id}/read` ikut menandainya dibaca.

**Dari polling ke realtime (nanti).** Saat ini FE melakukan polling `GET /conversations/{id}/messages?after=<id>`
(mis. tiap 3–5 detik saat layar chat terbuka) dan `GET /notifications/unread-count`. Untuk pindah ke SSE/WebSocket:
1. Tambah tabel/kanal event (mis. `LISTEN/NOTIFY` PostgreSQL `chat_<conversationId>` atau Redis pub/sub) dan
   publikasikan event setelah commit di `POST messages`, perubahan serah terima, dan notifikasi.
2. Sediakan `GET /api/conversations/{id}/stream` (SSE, `text/event-stream`, auth Bearer via query token sekali pakai)
   yang mengirim event `message`/`handover`; Next.js route handler bisa mengembalikan `ReadableStream`. Untuk
   WebSocket butuh server Node terpisah (Next.js route handler tidak mendukung upgrade).
3. Bentuk payload event = DTO yang sama (`Message`, `Handover`), jadi FE cukup mengganti sumber data; endpoint
   polling tetap ada sebagai fallback (mis. setelah reconnect, ambil `after=<id terakhir>`).

### 5.4 Pengambilan di kantor (barang `admin_titip`)
Jalur utama sama dengan §5.3 (pemilik menunjukkan QR, admin memindai di layar `admin-retrieval`).
Cadangan bila pemilik tidak bisa membuka QR: `POST /admin/inventory/{kode}/retrieval` dengan klaim
`disetujui`, verifikasi identitas & kepemilikan, catatan wajib → `handovers(method='admin_manual')`.

### 5.5 Otorisasi wilayah admin
`canManage(admin, entity)` = `admin.is_super_admin` **atau** lokasi entitas ada di subtree
`admin.lokasi_penugasan_id`, dengan lokasi entitas:
laporan → `reports.location_id`; laporan `admin_titip`/inventory → `inventory_items.location_id`;
klaim → lokasi laporan found-nya. Endpoint baca admin tidak dibatasi; endpoint ubah → 403
`"Di luar lokasi penugasan Anda."`. API mengirim flag `canManage` agar FE menyembunyikan tombol aksi.
Kategori dan konfigurasi matching hanya boleh diubah **super admin**; status akun pengguna boleh diubah
**semua admin** (bukan lintas admin: mengubah status akun admin lain wajib super admin).
Cek wilayah berlaku di SEMUA endpoint ubah admin: verifikasi/tolak & PATCH laporan (lokasi baru juga dicek), buat
laporan (lokasi simpan untuk titipan, lokasi kejadian untuk `source=user`), inventory (POST/PATCH/retrieval, termasuk
lokasi simpan tujuan), klaim, match, dan flag.

**Transisi status laporan manual (admin, `PATCH /admin/reports/{kode}`):** hanya ke status dasar atau `dibatalkan`.
Verifikasi lewat `/verify`; status turunan diatur sistem (409); `selesai` tidak dapat dibuka kembali; membuka kembali
`ditolak`/`dibatalkan` dan membatalkan wajib alasan; tidak bisa membatalkan laporan yang klaimnya sudah disetujui.

### 5.6 Analitik & dashboard
- Periode analitik memakai **tanggal kejadian** (`occurred_date`, WIB), bukan tanggal input, agar angka mengikuti kapan
  barang hilang/ditemukan dan bisa dihitung ulang untuk rentang historis.
- **Semester akademik:** Ganjil = 1 Agustus – 31 Januari, Genap = 1 Februari – 31 Juli; `period=semester` = semester
  berjalan sampai hari ini.
- "Laporan sah" = semua status kecuali `menunggu_verifikasi` & `ditolak` (laporan yang dibatalkan tetap dihitung
  sebagai laporan masuk). `inventoryStored` adalah snapshot saat ini. Definisi lengkap: api-contract §9 Analitik
  dan `src/lib/analytics.ts`.
- Dashboard memakai tanggal laporan dibuat untuk `monthlyTrend` (aktivitas operasional) dan analitik 30 hari untuk
  `successRate`.

---

## 6. Keputusan

### 6.1 Daftar keputusan

| # | Keputusan |
|---|---|
| 1 | README §8 tidak ada versi lengkap; alur klaim §5.3 dipakai, selaras use case "Ajukan Klaim Verifikasi" (bukti + jawaban ciri khusus + foto opsional). |
| 2 | Klaim punya layar sendiri; "Hubungi pelapor" → "Ajukan Verifikasi Kepemilikan"; chat dibuka setelah klaim disetujui; verifikator = penemu, admin untuk `admin_titip` & sengketa. |
| 3 | `source` = `user` \| `admin_titip` + `created_by_id`. Mapping FE: `deposit` → `admin_titip`, `admin` → `user` + `created_by_id` admin. |
| 4 | `Terverifikasi` → `aktif` (lost) / `menunggu_klaim` (found); tambah `tersimpan_lnf`. |
| 5 | Pemilik menunjukkan QR, penemu/admin memindai; token sekali pakai, disimpan hash, berlaku 30 menit, dirotasi tiap kali QR dibuka. |
| 6 | `users.lokasi_penugasan_id` + `is_super_admin`; lihat semua, ubah hanya di wilayah. |
| 7 | Laporan pengguna mulai `menunggu_verifikasi`; matching langsung berjalan dan terlihat oleh pelapor & admin; notifikasi ke pihak lawan setelah kedua laporan terverifikasi (§5.1). |
| 8 | `sudah_diambil` otomatis saat serah terima selesai; `selesai` = admin menutup arsip; `tidak_aktif` manual + alasan; `overdue` bila `tersimpan` > 90 hari. |
| 9 | Nama publik "Dimas A." + fakultas; nama lengkap setelah klaim disetujui. Pengguna hanya bisa mengubah email, telepon, avatar. |
| 10 | Kategori dari tabel (dikelola super admin); warna daftar tetap + `lainnya`. |
| 11 | Berkas di `backend/storage/uploads`, disajikan `GET /uploads/[file]`, di balik `StorageDriver`. |
| 12 | `token_version` cukup (logout = semua sesi akun berakhir). |
| 13 | Kategori & `match_config` = super admin; status akun pengguna = semua admin. |
| 14 | Klaim hanya untuk laporan found; penemu yang melihat laporan lost orang lain diarahkan membuat laporan found (prefill). Untuk laporan found `source=user` yang barangnya dititipkan ke kantor (punya inventory), verifikator tetap penemu; admin wilayah boleh memindai QR saat pengambilan. |
| 15 | Matching rule-v1: semantic leksikal (sinonim ID↔EN) sampai AI tersedia, `semanticMethod` dicatat jujur; visual `null` tanpa AI; pasangan < 40 tidak disimpan; laporan final → match `diabaikan`; notifikasi `match` sekali per pasangan bila kedua laporan terverifikasi & skor ≥ `minScore`. |
| 16 | Middleware CORS memakai runtime **edge** (default), bukan `nodejs`: middleware Node meng-clone body request sehingga upload multipart besar kadang sampai ke handler tanpa field. `CORS_ORIGINS` tetap dibaca saat runtime. |
| 17 | AiService: `POST /autofill` (15 dtk) & `/embed` (5 dtk), `AI_SERVICE_TOKEN` opsional selama AI mati, wajib sama di backend/service saat aktif; semua kegagalan → fallback. |
| 18 | Admin tidak mengajukan klaim (403). Untuk barang titipan, admin yang menyetujui klaim menjadi `holder` (lawan bicara pengklaim); untuk barang pengguna yang disengketakan, admin memutuskan tetapi lawan bicara tetap penemu. |
| 19 | Saat sengketa/titipan, penemu tidak menerima bukti klaim maupun `referenceCiriKhusus`; klaim ditahan diberi flag `onHold`. |
| 20 | Kedaluwarsa serah terima dievaluasi lazy (lihat §4.3); QR punya TTL 30 menit sendiri dan dirotasi tiap dibuka. |
| 21 | Notifikasi chat digabung satu per percakapan per penerima; polling memakai `after=<id>` (SSE/WebSocket direncanakan, §5.3). |
| 22 | Urutan kunci baris laporan → klaim → serah terima di semua transaksi terkait (anti race & anti deadlock). |
| 23 | Analitik berbasis tanggal kejadian; semester Ganjil Agustus–Januari, Genap Februari–Juli; `inventoryStored` snapshot (§5.6). |
| 24 | Transisi status laporan manual admin dibatasi ke status dasar/`dibatalkan` dengan aturan di §5.5; `selesai` tidak dapat dibuka kembali. |
| 25 | Inventory manual hanya `selesai`/`tidak_aktif`; `tidak_aktif` menutup laporan terkait (§4.4). |
| 26 | Slug kategori dibentuk dari nama saat dibuat dan tidak berubah; tidak ada hapus kategori. |
| 27 | Detail pengguna admin memuat kontak; daftar tidak (privasi). Rating pengguna = rata-rata rating serah terima sebagai pemegang barang. |
| 28 | Pencarian barang punya dua metode: (a) deskripsi bebas dinilai TF-IDF leksikal + sinonim/frasa ID↔EN (`GET /reports/search`, offline & deterministik); (b) foto referensi → YOLO crop + CLIP deskripsi → deskripsi dipakai sebagai kueri (a) (`POST /ai/search-by-photo`). Keduanya hanya memakai data publik; `searchScore` 0–100 menyatakan relevansi. |

---

## 7. TODO integrasi FE (untuk Prompt 6)

Perubahan UI Flutter hanya dikerjakan pada fase integrasi.

1. **`AdminCreateReport`** (`lib/screens/admin_screens.dart` ±baris 877): hentikan penggabungan
   `Ciri khusus: …` ke `description`; kirim sebagai `ciriKhusus` terpisah. Kirim `source`
   `admin_titip`/`user` (bukan `deposit`/`admin`), `categoryId`, `colorCode`, `locationId`, `storage{…}`.
2. **`ReportForm`** (`lib/screens/user_screens.dart` `_submit`): field ciri khusus saat ini dibuang —
   kirim sebagai `ciriKhusus`. Warna jadi dropdown daftar tetap + "Lainnya". Foto wajib untuk found.
3. **`Report` model**: baca `statusLabel` untuk tampilan; tambah `ciriKhusus?`, `canManage`, `myClaim`.
   Ganti perbandingan string status lama (`'Resolved'`, `'Matched'`, `'Cancelled'`, `'Siap diambil'`, …)
   dengan kode status.
4. **`ItemDetail`**: ganti "Hubungi pelapor" → "Ajukan Verifikasi Kepemilikan" (found) /
   "Saya menemukan barang ini" (lost). Tampilkan status klaim saya bila sudah ada.
5. **Layar baru**: form klaim, daftar/detail klaim, tinjau klaim (penemu), antrian klaim admin,
   kelola kategori admin.
6. **Chat**: hapus jalur pembuatan chat dari detail barang & `chat-empty`; percakapan hanya dari klaim
   disetujui. Tangani 409 (terkunci) dan status `ditutup`.
7. **QR**: `QRPage` ditampilkan ke pemilik — ubah teks "Pihak penerima memindai QR" menjadi
   "Tunjukkan QR ini kepada penemu/petugas"; `ScannerScreen` untuk penemu/admin. `admin-retrieval`:
   tambahkan pemindai QR, form manual jadi cadangan.
8. **Admin**: sembunyikan tombol aksi bila `canManage=false`; tampilkan lokasi penugasan dari `GET /me`.
9. **Auth**: simpan token (remember me), kirim Bearer, arahkan ke `session-expired` saat 401.
10. **Gambar**: `image` berupa URL dari `GET /uploads/...`; gambar private (bukti klaim, lampiran chat)
    dimuat dengan header `Authorization`.
## Integrasi branch `feat/maysha-frontend`

Branch dimulai dari frontend Maysha `f974d06`. APK uji menggunakan
`https://temuunair-backend.onrender.com/api`. Beranda dan aset mengambil
acuan frontend Maysha; login, laporan, rekomendasi, dan serah terima memakai
data API. Detail laporan menampilkan rekomendasi untuk mode pencari maupun
penemu, sesuai ambang backend.

APK Maysha memakai publikasi langsung dan tombol **Hubungi pelapor** dari
desain asli. Search tetap memakai pencarian deskripsi yang tersedia;
rekomendasi kedua peran mengikuti ambang admin dan autofill temuan memakai
YOLO melalui layanan AI. Ciri khusus tetap hanya terlihat oleh pihak yang
berhak sesuai kontrak.

Migrasi `0003_direct_contact.sql` menambahkan penanda kontak langsung pada
relasi transaksi. Status internal `kontak` tidak memblokir rekomendasi,
membutuhkan persetujuan klaim, ataupun mereservasi barang. Kunci laporan
diurutkan agar konfirmasi jadwal yang bersaing hanya mereservasi satu
transaksi. Pembatalan/kedaluwarsa melepas reservasi kontak langsung;
pemindaian QR sah mengunci chat transaksi itu. Data historis mempertahankan
alur klaim lama.

**Regresi realme 8:** dari beranda atau pencarian, pengguna memilih laporan
aktif miliknya sebelum kontak. Pencari juga boleh memilih chat tanpa laporan.
Pemilik bisa melengkapi tautan kosong pada chat langsung sebelum reservasi;
pasangan yang sudah diisi tidak diganti. QR menyelesaikan pasangan tertaut
saja, dan hanya pemilik yang belum memberi rating dapat menilai.

APK memisahkan hasil pencarian selesai dari hasil aktif. Relevansi pencarian
di bawah 10/100 tetap bisa dibuka di kelompok tersendiri (bukan ambang matching).
Inventaris aktif mengikuti tiga status `inventoryStored`; lainnya di riwayat.
Jika layanan AI tidak memberikan warna, saran lokal membandingkan warna tengah dan tepi foto,
mengabaikan hasil ambigu dan mengutamakan pilihan manual. Ringkasan manajemen
mengikuti `dashboard.totals`, waktu log ditampilkan dalam WIB, dan menonaktifkan
inventaris memerlukan konfirmasi di aplikasi.

Rilis Android `Temu Unair` 1.0.1+2 menggunakan logo TemuUNAIR dan ID paket
`com.example.isit`. Build produksi memakai `TEMU_KEYSTORE` dan `TEMU_KEY_PASS`
dari lingkungan build dengan alias `temuunair`. Tanpa keystore, hasil release
belum ditandatangani. Pembaruan di tempat membutuhkan sertifikat yang sama.

Android 1.0.2+3: label launcher `TemuUnair`, berkas `TemuUNAIR.apk`.
Formulir menandai isian wajib dengan bintang merah. Kondisi dan ciri khusus
nonkosong wajib untuk temuan termasuk laporan admin atas nama pengguna.
Deskripsi pembuatan laporan di aplikasi minimal 10 karakter. Pemilih tanggal
kejadian dibatasi sampai hari ini (WIB). Jadwal pertemuan harus di masa depan.
Jika penyimpanan berhasil tetapi daftar gagal dimuat ulang, tampilkan peringatan
untuk memuat ulang, bukan meminta pengguna mengirim ulang.
Pintasan registrasi barang fisik membuka formulir admin dengan sumber titipan;
pintasan pengambilan membuka daftar serah terima akun untuk memilih transaksi
dan melanjutkan dengan QR. Pelaporan informasi memerlukan detail barang terkait.
Kegagalan memuat klaim atau serah terima menawarkan percobaan ulang.
