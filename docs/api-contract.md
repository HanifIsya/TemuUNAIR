# TemuUNAIR — Kontrak API

> Status: **v1.7 — semua endpoint terimplementasi** (kecuali ekspor analitik → 501, fase akhir) (diimplementasikan bertahap — Prompt 1: auth & profil; Prompt 2: meta, berkas, laporan, simpanan,
> notifikasi, verifikasi/tolak admin; Prompt 3: matching, rekomendasi, admin matching, AiService; Prompt 4: klaim, chat,
> serah terima & QR, pengambilan manual admin; Prompt 5: fitur admin sisanya; Prompt 6: pencarian deskripsi (TF-IDF),
> pencarian lewat foto referensi (YOLO + CLIP), sort & paginasi konsisten). Desain data, status, dan alur: [`backend-design.md`](./backend-design.md).
> Field objek respons disamakan dengan `lib/app/models.dart` (camelCase) agar `fromJson` di Flutter
> memetakan 1:1; field tambahan diberi tanda **(+)**.

## 0. Konvensi

| Hal | Aturan |
|---|---|
| Base URL | API: `http://localhost:3000/api`. Berkas: `http://localhost:3000/uploads/{fileKey}` (di luar `/api`). |
| Auth | `Authorization: Bearer <JWT>`. Payload: `{ sub, role, sa, tv }` (`sa` = `is_super_admin`, `tv` = `token_version`). Role & wilayah selalu dicek ulang dari DB pada mutasi. |
| Sukses | `{ "data": ... }` |
| List | `{ "data": { "items": [...], "page": 1, "limit": 20, "total": 57 } }` — `page` (default 1), `limit` (default 20, maks 100) |
| Error | `{ "error": "pesan Indonesia", "details"?: ... }` — 422 berisi `details.issues` dari Zod |
| Tampilan error Android 1.0.2 | Untuk 422 gunakan `details.issues[].message` (maksimal dua pesan berbeda), dengan label Indonesia berdasarkan `path` untuk pesan teknis. Jika rincian kosong gunakan `error`. Temuan wajib menyertakan `condition`, `imageUploadId` dan `ciriKhusus` yang tidak kosong setelah trim. |
| HTTP | 200 · 201 · 204 · 400 body rusak · 401 belum/expired login · 403 role, kepemilikan, atau **wilayah** (`"Di luar lokasi penugasan Anda."`) · 404 · 409 konflik state · 422 validasi |
| ID | Path memakai `TMU-xxxx`, `INV-xxx`, `KLM-xxxx`, `TRX-UNAIR-xxxxx`. Percakapan/pesan/notifikasi/user/match/kategori: integer (percakapan dikirim sebagai string karena `Conversation.id: String`). |
| Status | Objek berstatus mengirim `status` (kode) + `statusLabel`. |
| Waktu | ISO 8601 UTC di field `...At`; field tampilan (`date`, `time`, `...Label`) diformat WIB. |
| CORS | `CORS_ORIGINS` (pisah koma), termasuk untuk `/uploads/*`. |

Kolom **Auth**: `—` publik · `user` = login role apa pun · `admin` = role admin · `admin*` = admin
dengan `canManage` atas entitas (wilayah atau super admin) · `super` = super admin.

---

## 1. Objek bersama

### 1.1 `Report` (kartu & daftar) — cocok `class Report`

```json
{
  "id": "TMU-2481",
  "type": "found",
  "name": "AirPods Pro Gen 2",
  "category": "Elektronik",
  "color": "Putih",
  "location": "Perpustakaan Kampus B",
  "date": "12 Okt 2025, 09.40",
  "description": "Ditemukan di meja area baca lantai 2. Casing dan earbuds dalam kondisi baik.",
  "status": "menunggu_klaim",
  "statusLabel": "Menunggu Klaim",
  "score": 95,
  "image": "http://localhost:3000/uploads/7f3c9a1e.jpg",
  "owner": "Dimas A.",
  "source": "user",
  "inventoryId": null,
  "adminNotes": null,

  "categoryId": 1,
  "colorCode": "putih",
  "locationId": 3,
  "occurredDate": "2025-10-12",
  "occurredTime": "09:40",
  "createdAt": "2025-10-12T02:45:11Z",
  "isMine": false,
  "isSaved": true,
  "searchScore": 87
}
```

| Field | Keterangan |
|---|---|
| `color` | Label warna; bila `colorCode = "lainnya"` berisi teks `colorOther`. |
| `date` | `d MMM yyyy, HH.mm` WIB (tanpa jam bila `occurredTime` null). |
| `score` | Skor match tertinggi (≥ `minScore`, match tidak `diabaikan`, laporan lawan belum final) yang **relevan bagi penonton**: laporan milik sendiri → match dengan laporan lawan yang sudah terverifikasi; laporan orang lain → match dengan laporan milik penonton; admin → match apa pun. Selain itu `null`. |
| `searchScore` | **(+)** Relevansi pencarian deskripsi 0–100 (TF-IDF leksikal). Terisi hanya pada `GET /reports/search` & `POST /ai/search-by-photo`; di endpoint lain `null`. |
| `owner` | Nama tampilan pelapor: nama depan + inisial. `admin_titip` → `"Admin L&F"`. Admin melihat nama lengkap. |
| `source` | `user` \| `admin_titip`. |
| `adminNotes` | Hanya terisi untuk admin. |

### 1.2 `ReportDetail` = `Report` +

```json
{
  "locationText": "Meja area baca lantai 2",
  "additionalInfo": null,
  "condition": "baik",
  "conditionLabel": "Baik",
  "reporter": { "name": "Dimas A.", "initials": "DA", "affiliation": "Fakultas Vokasi", "verified": true },
  "canEdit": false,
  "canCancel": false,
  "canClaim": true,
  "myClaim": null,
  "openClaimsCount": 0
}
```

- `ciriKhusus` & `nomorSeri`: key **hanya ada** bila penonton = pelapor atau admin. Untuk lainnya key dihilangkan.
- `canClaim`: `true` bila laporan found, publik, bukan milik penonton, belum ada klaim `disetujui`,
  dan penonton belum punya klaim terbuka.
- `myClaim`: `{ "id": "KLM-0007", "status": "menunggu_verifikasi", "statusLabel": "Menunggu Verifikasi", "conversationId": null }` bila ada.
- `openClaimsCount`: hanya untuk pelapor & admin.
- Versi admin menambah: `canManage`, `reporter.id`, `reporter.nimNip`, `reporter.name` (lengkap),
  `createdBy { id, name }`, `depositor { name, nimNip, phone }`, `rejectReason`, `verifiedAt`, `verifiedBy`.

### 1.3 `InventoryItem` — cocok `class InventoryItem`

```json
{
  "id": "INV-091",
  "reportId": "TMU-2481",
  "name": "AirPods Pro Gen 2",
  "image": "http://localhost:3000/uploads/7f3c9a1e.jpg",
  "storage": "Kantor L&F Kampus B • Rak B-12",
  "condition": "Baik",
  "status": "menunggu_pengambilan",
  "statusLabel": "Menunggu Pengambilan",

  "conditionCode": "baik",
  "category": "Elektronik",
  "storageDetail": { "locationId": 7, "location": "Kantor L&F Kampus B", "room": "R. 104", "cabinet": "Rak B", "storageCode": "B-12" },
  "receivedAt": "2025-10-12T03:00:00Z",
  "receivedBy": "Admin Putri",
  "depositor": { "name": "Satpam Perpus", "nimNip": null, "phone": null },
  "source": "admin_titip",
  "overdue": false,
  "canManage": true
}
```

`condition` = label (FE menampilkannya langsung); kode di `conditionCode`. `overdue`: `tersimpan` > 90 hari.

### 1.4 `Conversation` — cocok `class Conversation`

Selalu dari sudut pandang penonton (field nama = lawan bicara).

```json
{
  "id": "12",
  "name": "Dimas Arya Pratama",
  "initials": "DA",
  "affiliation": "Fakultas Vokasi",
  "itemId": "TMU-2481",
  "itemName": "AirPods Pro Gen 2",
  "itemImage": "http://localhost:3000/uploads/7f3c9a1e.jpg",
  "reportStatus": "Menunggu Pertemuan",
  "transactionStatus": "Menunggu Jadwal",
  "preview": "Kita bisa atur serah terima di Pos Satpam.",
  "time": "10.28",
  "unread": 2,

  "reportStatusCode": "menunggu_pertemuan",
  "transactionStatusCode": "menunggu_jadwal",
  "claimId": "KLM-0007",
  "myRole": "owner",
  "avatarUrl": null,
  "locked": false,
  "lockedAt": null,
  "lastMessageAt": "2025-10-12T03:28:00Z",
  "activeHandoverId": "TRX-UNAIR-90241"
}
```

- `reportStatus` & `transactionStatus` = **label** (FE `ChatList` membandingkan label); kode di `...Code`.
- `name` = nama lengkap (boleh, karena klaim sudah disetujui).
- `myRole`: `owner` (pengklaim) \| `holder` (penemu/admin).
- `time`: `HH.mm` hari ini, `Kemarin`, nama hari singkat (≤ 7 hari), selain itu `dd MMM`.
- `avatarUrl` = foto profil pengguna, **tidak pernah** foto barang. Urutan list: `lastMessageAt` desc.

### 1.5 `Message` — cocok `class Message`

```json
{ "id": 3, "mine": false, "text": "Kita bisa atur serah terima di Pos Satpam Kampus B.", "time": "10.28",
  "kind": "text", "attachmentUrl": null, "createdAt": "2025-10-12T03:28:00Z" }
```
`kind`: `text` | `image` | `system` (pesan sistem selalu `mine: false`).

### 1.6 `AppNotification` — cocok `class AppNotification`

```json
{ "id": 1, "type": "match", "title": "Kecocokan baru 95%", "text": "AirPods Pro Gen 2 cocok dengan laporanmu.", "unread": true,
  "createdAt": "2025-10-12T02:50:00Z", "link": { "route": "item", "refId": "TMU-2481" } }
```
`type`: `match` | `chat` | `appointment` | `report` | `claim` | `handover` | `system`.
`link.route` = nama route FE (`item`, `claim-detail`, `claim-review`, `chat-room`, `appointment`, `qr-code`, `admin-claim`, …).

### 1.7 `Match`

```json
{
  "id": 41, "score": 92, "band": "tinggi", "bandLabel": "Potensi kecocokan tinggi",
  "status": "baru", "statusLabel": "Baru",
  "components": { "semantic": 0.94, "attribute": 0.9, "visual": null, "location": 1.0, "time": 0.8, "semanticMethod": "lexical" },
  "matchedAttributes": ["deskripsi", "kategori", "warna", "lokasi"],
  "differentAttributes": ["waktu"],
  "lost": { "...": "Report" }, "found": { "...": "Report" },
  "computedAt": "2025-10-12T02:50:00Z",
  "disclaimer": "Skor kecocokan adalah rekomendasi sistem, bukan bukti kepemilikan."
}
```
Ciri khusus & nomor seri tidak pernah menjadi input skor maupun ditampilkan. `lost`/`found` berbentuk `Report`
(§1.1) dari sudut pandang penonton.

| Komponen | Cara hitung (rule-v1) |
|---|---|
| `semantic` | Cosine embedding teks (nama + deskripsi) dari layanan AI bila **kedua** laporan punya embedding (`semanticMethod: "embedding"`); selain itu kemiripan **leksikal**: tokenisasi, stopword ID/EN, sinonim ID↔EN (dompet=wallet, hitam=black, hp=ponsel, tumbler=botol minum, …) → 0,7 × overlap nama + 0,3 × Dice nama+deskripsi (`semanticMethod: "lexical"`). |
| `attribute` | 0,6 × kategori sama + 0,4 × warna (sama = 1, serumpun mis. navy~biru = 0,5; `lainnya` dibandingkan lewat `colorOther`). Kondisi diabaikan. |
| `visual` | Cosine embedding gambar dari layanan AI; `null` bila salah satu tidak punya. |
| `location` | Sama = 1; satu di dalam yang lain / sesama titik satu gedung = 0,75; beda gedung satu kampus (atau kampus vs titik di dalamnya) = 0,4; beda kampus = 0. |
| `time` | Temuan > 24 jam sebelum kehilangan = 0; ≤ 24 jam sebelum s.d. tepat sesudah = 1; lalu turun linear sampai 0 pada `dateWindowDays`. |

Skor = Σ bobot × komponen / Σ bobot komponen yang tidak `null` (dibulatkan 0–100). Band: `tinggi` ≥ `highScore`,
`tinjau` ≥ `minScore`, selain itu `rendah`. Pasangan dengan skor < 40 tidak disimpan.
`matchedAttributes`/`differentAttributes` memakai label: `deskripsi`, `kategori`, `warna`, `lokasi`, `waktu`, `foto`.

### 1.8 `Claim`

```json
{
  "id": "KLM-0007",
  "status": "menunggu_verifikasi",
  "statusLabel": "Menunggu Verifikasi",
  "foundReport": { "...": "Report" },
  "lostReport": { "...": "Report atau null" },
  "claimant": { "name": "Maysha Putri", "initials": "MP", "affiliation": "Fakultas Sains dan Teknologi" },
  "matchScore": 95,
  "proofText": "Saya kehilangan AirPods ini saat belajar di perpustakaan, case ada di tas.",
  "ciriAnswer": "Ada ukiran huruf M di bagian bawah casing",
  "proofImages": ["http://localhost:3000/uploads/c1b2a3.jpg"],
  "referenceCiriKhusus": "Ukiran kecil \"M\" di bagian bawah casing",
  "verifier": "penemu",
  "disputed": false,
  "canReview": true,
  "canCancel": false,
  "reviewNote": null,
  "conversationId": null,
  "createdAt": "2025-10-12T03:30:00Z",
  "reviewedAt": null
}
```

| Field | Siapa yang menerima |
|---|---|
| `proofText`, `ciriAnswer`, `proofImages` | pengklaim, verifikator (penemu bila bukan sengketa), admin |
| `referenceCiriKhusus` (= `reports.ciri_khusus`) | **hanya** verifikator & admin — tidak pernah ke pengklaim |
| `claimant.*` untuk penemu | nama depan + inisial sebelum disetujui |

`verifier`: `penemu` \| `admin`. `canReview` dihitung server (penemu non-sengketa, atau admin*).
- `onHold: true` — klaim masih `menunggu_verifikasi` tetapi ada klaim LAIN yang `disetujui` untuk barang yang sama
  (ditahan; approve → 409 sampai klaim itu dibatalkan, lalu ditolak otomatis bila serah terima selesai).
- `canCancel` — pengklaim, saat `menunggu_verifikasi` atau `disetujui`.
- Saat **sengketa** atau barang **titipan**, penemu/holder bukan verifikator: tidak menerima `proofText`,
  `ciriAnswer`, `proofImages`, maupun `referenceCiriKhusus`.
- Admin juga menerima `claimant.nimNip`.

### 1.9 `Handover`

```json
{
  "id": "TRX-UNAIR-90241",
  "status": "terjadwal", "statusLabel": "Terjadwal",
  "method": "qr",
  "item": { "id": "TMU-2481", "name": "AirPods Pro Gen 2", "image": "http://localhost:3000/uploads/7f3c9a1e.jpg" },
  "claimId": "KLM-0007", "conversationId": "12", "inventoryId": null,
  "scheduledAt": "2025-10-12T06:00:00Z", "dateLabel": "12 Oktober 2025", "timeLabel": "13.00 WIB",
  "location": "Pos Satpam Kampus B", "locationId": 11,
  "note": "Saya memakai jaket biru.",
  "myRole": "owner",
  "proposedByMe": false,
  "canAccept": true,
  "canShowQr": false,
  "canScan": false,
  "qrExpiresAt": null,
  "completedAt": null,
  "rating": null
}
```
`myRole`: `owner` (menunjukkan QR) \| `holder` (memindai) \| `admin`.

### 1.10 `User` (me)

```json
{
  "id": 3, "nimNip": "042211533001", "name": "Maysha Putri", "initials": "MP",
  "email": "maysha.putri@unair.ac.id", "phone": "081234567890",
  "role": "user", "isSuperAdmin": false,
  "civitasType": "mahasiswa", "faculty": "Fakultas Sains dan Teknologi", "studyProgram": "Sistem Informasi",
  "position": null, "lokasiPenugasan": null,
  "avatarUrl": null, "status": "aktif", "statusLabel": "Aktif", "verified": true,
  "notificationPrefs": { "match": true, "chat": true, "handoverReminder": true }
}
```
Admin: `position` ("Petugas Kampus B"), `lokasiPenugasan { id, name, path: "Kampus B › Perpustakaan" }`.

### 1.11 `Category`

```json
{ "id": 1, "slug": "elektronik", "name": "Elektronik", "sortOrder": 1, "active": true }
```

---

## 2. Auth

### `POST /auth/login` — —
```json
{ "nimNip": "042211533001", "password": "rahasia", "remember": true, "portal": "user" }
```
| Field | Aturan |
|---|---|
| `nimNip` | string min 6 |
| `password` | string min 4 |
| `remember` | opsional; `true` → JWT 30 hari, selain itu 12 jam |
| `portal` | opsional `user` \| `admin`; `admin` untuk akun non-admin → **403** `"Akun ini tidak terdaftar sebagai admin."`. Tidak pernah memberi role. |

200 `{ "data": { "token": "eyJ…", "expiresAt": "2025-11-11T03:00:00Z", "user": User } }`
· 401 `"Identitas atau kata sandi tidak sesuai. Coba kembali."` · 403 akun ditangguhkan/diblokir · 422.

### `GET /auth/me` — user → 200 `{ "data": User }` · 401 → FE ke `session-expired`.
### `POST /auth/logout` — user → menaikkan `token_version` (semua sesi akun berakhir). 204.

### Utilitas
| Method | Path | Auth | Respons |
|---|---|---|---|
| GET | `/health` | — | 200 `{ "data": { "status": "ok", "time": "…" } }` — cek server + DB (dipakai skrip uji) |
| GET | `/admin/health` | admin | 200 `{ "data": { "status": "ok", "role": "admin", "isSuperAdmin": false } }` — memverifikasi otorisasi role (user → 403, tanpa token → 401) |

---

## 3. Profil, meta, berkas

### `GET /me` — user → `{ "data": User }`

### `PATCH /me` — user
```json
{ "email": "maysha.putri@unair.ac.id", "phone": "081234567890", "avatarUrl": "http://localhost:3000/uploads/a1.jpg" }
```
Field lain (`name`, `nimNip`, `role`, `faculty`, `studyProgram`, `lokasiPenugasan`) → 422. 200 `User`.

### `PATCH /me/settings` — user
```json
{ "notificationPrefs": { "match": true, "chat": false, "handoverReminder": true } }
```

### `GET /me/summary` — user
```json
{ "data": { "totalReports": 4, "lostReports": 2, "foundReports": 2, "matched": 1, "completed": 1, "savedItems": 3, "openClaims": 1, "claimsToReview": 0, "activeConversations": 1 } }
```

### `GET /meta` — user
```json
{
  "data": {
    "categories": [ { "id": 1, "slug": "elektronik", "name": "Elektronik" } ],
    "colors": [ { "code": "hitam", "label": "Hitam" }, { "code": "putih", "label": "Putih" }, { "code": "lainnya", "label": "Lainnya" } ],
    "locations": [ { "id": 4, "parentId": 2, "name": "Perpustakaan Kampus B", "path": "Kampus B › Perpustakaan Kampus B", "kind": "gedung", "isMeetingPoint": false, "isStorage": false } ],
    "meetingPoints": [ { "id": 11, "name": "Pos Satpam Kampus B" }, { "id": 12, "name": "Lobby Perpustakaan" }, { "id": 13, "name": "Kantor Lost & Found" } ],
    "conditions": [ { "code": "baik", "label": "Baik" }, { "code": "rusak_ringan", "label": "Rusak ringan" }, { "code": "rusak_berat", "label": "Rusak berat" } ],
    "suggestedKeywords": ["Elektronik", "Dompet", "Kunci", "Dokumen", "Botol minum"],
    "statusLabels": { "report": { "menunggu_verifikasi": "Menunggu Verifikasi" }, "claim": {}, "handover": {}, "inventory": {}, "conversation": {} },
    "matchMinScore": 75
  }
}
```
Juga dikirim: `sources` (kode → label sumber laporan) dan `statusLabels.account`, `statusLabels.matchBand`.
Hanya kategori `active`. Daftar warna lengkap: backend-design §4.7.

### `POST /uploads` — user (`/api/uploads`)
`multipart/form-data`: `file` (jpg/png/webp, maks 5 MB), `purpose` = `report` \| `claim_proof` \| `chat` \| `avatar`.

Formulir laporan memakai `purpose=report` baik untuk foto kamera maupun galeri. Membatalkan pemilihan tidak mengirim unggahan.
Visibilitas ditentukan server: `report`/`avatar` → `public`; `claim_proof`/`chat` → `private`.
201:
```json
{ "data": { "id": 55, "url": "http://localhost:3000/uploads/c1b2a3d4e5.jpg", "visibility": "private", "mime": "image/jpeg", "sizeBytes": 183422 } }
```
422 tipe/ukuran. Disimpan via `StorageDriver` lokal di `backend/storage/uploads`.

### `GET /uploads/{fileKey}` (di luar `/api`)
- `public` → 200 berkas, tanpa auth, `Cache-Control: public, max-age=86400`.
- `private` → wajib Bearer; diizinkan untuk pengunggah, pihak klaim/percakapan terkait, dan admin
  (`Cache-Control: private, no-store`).
- Semua respons berkas: `X-Content-Type-Options: nosniff`, `Content-Security-Policy: default-src 'none'`.
- Tipe berkas saat unggah ditentukan dari **magic bytes** (JPEG `FF D8 FF`, PNG `89 50 4E 47…`, WebP `RIFF….WEBP`),
  bukan dari nama/Content-Type kiriman klien.
  Selain itu **404** (tidak membocorkan keberadaan berkas).
- `fileKey` divalidasi ketat (`^[a-f0-9]{16,64}\.(jpg|png|webp)$`) untuk mencegah path traversal.

### `POST /ai/autofill` — user
```json
{ "uploadId": 55 }
```
200 bila layanan AI menjawab:
```json
{ "data": { "available": true, "suggestions": { "name": "AirPods Pro Gen 2", "categoryId": 1, "category": "Elektronik", "colorCode": "putih", "colorOther": null, "color": "Putih", "attributes": ["casing putih"] }, "confidence": 0.82 } }
```
- Kategori dari AI dipetakan ke kategori aktif (nama/slug, tanpa beda huruf besar); tidak dikenal → `categoryId: null`.
- Warna dipetakan ke kode tetap lewat sinonim (mis. "Black" → `hitam`); tidak dikenal → `colorCode: "lainnya"` + `colorOther`.
- AI dinonaktifkan, layanan error, respons tidak sesuai kontrak, atau timeout 15 detik → 200
  `{ "data": { "available": false, "suggestions": null, "reason": "disabled", "message": "Layanan AI belum diaktifkan. Coba pencarian kata kunci atau lengkapi detail manual." } }`.
  `reason`: `disabled` (konfigurasi opsional kosong), `unavailable` (error/timeout/sibuk), atau `uncertain`
  (model abstain). `message` menjelaskan alternatif manual. Field baru bersifat aditif untuk klien lama.
- Nama/kategori yang tidak yakin tidak diisi; warna di bawah ambang juga `null`, tanpa atribut/deskripsi warna palsu.
- 404 bila berkas tidak ada/tidak boleh diakses; 422 bila berkas private (auto-fill hanya untuk foto `purpose=report`).

### `POST /ai/search-by-photo` — user
```json
{ "uploadId": 55, "type": "found", "page": 1, "limit": 20 }
```
Metode ML #2 — cari barang lewat **foto referensi**. Alur: foto → layanan AI (YOLO memcrop objek,
CLIP mendeteksi isi → deskripsi) → deskripsi dipakai sebagai kueri pencarian deskripsi (metode #1).

200 bila layanan AI menjawab:
```json
{
  "data": {
    "available": true,
    "description": "Dompet, warna hitam, kulit, zipper",
    "attributes": ["kulit", "zipper"],
    "confidence": 0.82,
    "results": { "items": [ /* Report, dengan searchScore */ ], "page": 1, "limit": 20, "total": 3, "method": "lexical" }
  }
}
```
| Field | Keterangan |
|---|---|
| `uploadId` | id unggahan `purpose=report` (publik) yang boleh diakses penonton — dipakai sebagai foto referensi. |
| `type` | `lost` \| `found`; default `found` (pencari mencari barang yang **ditemukan**). |
| `description` | Deskripsi hasil analisis YOLO+CLIP; bila layanan tidak mengirim `description`, backend menyusunnya dari `name` + `color` + `attributes`. Dipakai sebagai kueri pencarian. |
| `results` | Hasil pencarian deskripsi dengan bentuk yang sama seperti `GET /reports/search`. |
| `available` | `false` bila `AI_SERVICE_URL` kosong / layanan gagal / timeout → `{ "data": { "available": false, "description": null, "attributes": [], "confidence": null, "results": null } }`. Tidak pernah berpura-pura. |
- Respons `available:false` juga menyertakan `reason` (`disabled`, `unavailable`, `uncertain`) dan `message`,
  sama dengan autofill. Model yang abstain tidak diteruskan menjadi pencarian warna-saja.
- 404 bila berkas tidak ada/tidak boleh diakses; 422 bila berkas private atau body tidak valid.
- Hasil hanya **rekomendasi** — bukan bukti kepemilikan.

---

## 4. Laporan (user)

### `GET /reports` — user
Hanya status publik (bukan `menunggu_verifikasi`/`ditolak`/`dibatalkan`).

| Query | Keterangan |
|---|---|
| `q` | teks bebas: nama, deskripsi, kategori, warna, lokasi (tidak pernah mencari di `ciri_khusus`) |
| `type` | `lost` \| `found` |
| `categoryId`, `colorCode`, `locationId` | filter (`locationId` mencakup turunannya) |
| `dateFrom`, `dateTo` | `YYYY-MM-DD` atas `occurredDate` |
| `status` | kode |
| `sort` | `recent` (default) \| `score` (skor relevan bagi penonton menurun, `null` di belakang, lalu terbaru) |

200 list `Report`.

### `GET /reports/search` — user
Pencarian **deskripsi** (metode ML #1). `q` = teks bebas yang ditulis penemu barang
("dompet kulit cokelat ada kartu atm"), minimal 2 karakter.

| Query | Keterangan |
|---|---|
| `q` | wajib, 2–200 karakter. Bebas — boleh kata kunci, nama barang, warna, atau kalimat deskripsi. |
| `type`, `categoryId`, `colorCode`, `locationId`, `dateFrom`, `dateTo`, `status` | filter (sama seperti `GET /reports`) |
| `sort` | `relevance` (default) = skor TF-IDF menurun; `recent` = laporan terbaru dulu (skor tetap dihitung). |
| `page`, `limit` | paginasi (default 1 / 20, maks 100) |

Cara kerja: kueri dipecah menjadi token kanonik (stopword ID/EN dibuang, sinonim ID↔EN dan
frasa dinormalkan: `wallet`↔`dompet`, `kartu tanda mahasiswa`↔`ktm`), lalu setiap laporan publik
dinilai dengan **TF-IDF** (token yang jarang muncul di korpus berbobot lebih besar; frasa utuh
pada nama+deskripsi mendapat bonus kecil). Hasil diurutkan menurut relevansi (default) atau
terbaru (`sort=recent`).

200:
```json
{ "data": { "items": [ /* Report + searchScore 0–100 */ ], "page": 1, "limit": 20, "total": 7, "method": "lexical" } }
```
- `method` = `"lexical"` — peringkat memakai TF-IDF leksikal, **tanpa** layanan AI (deterministik & offline).
  Embedding AI dipakai untuk pencocokan laporan hilang ↔ temuan (`score.semantic`), bukan untuk peringkat pencarian.
- Hanya laporan **publik**; `ciri_khusus`/`nomor_seri` tidak pernah menjadi input (tidak bisa dicari, tidak ikut skoring).
- `total` = jumlah seluruh laporan yang cocok; `items` = halaman dari **seluruh** kandidat yang diranking
  (tidak ada batas 200 — kandidat diambil sebagai kolom ringan, baris lengkap hanya untuk halaman yang diminta).
- Hasil dengan skor tampilan 0 dibuang **sebelum** `total`, `sort=recent`, dan pemotongan halaman.
  Jika kueri memuat token non-warna, sekurangnya satu token non-warna harus cocok; warna saja tidak cukup.
  Kueri yang hanya menyebut warna tetap didukung.
- Sinonim juga mencakup USB drive/flashdisk, papan ketik/keyboard, komputer jinjing/laptop,
  pelindung kepala/helm, buku tulis, handbag, dan stuffed toy/boneka. Bila hasil exact kosong,
  typo satu edit/transposisi dapat dikoreksi ke kosakata barang yang tidak ambigu. Tidak mengoreksi
  angka/kode, token pendek, atau merek arbitrary; hasil exact selalu didahulukan.
- `q` yang hanya berisi stopword (mis. "yang dan") → 200 dengan `total: 0`.

> `GET /reports?q=` tetap tersedia sebagai pencarian cepat substring persis (filter/feed).
> Halaman pencarian memakai `GET /reports/search` agar deskripsi bebas ikut dicocokkan.

### `GET /reports/recommendations` — user → list `Report` milik **orang lain** (terverifikasi, belum final) yang cocok ≥ `minScore` dengan laporan penonton, urut `score` menurun. Paginasi `page`/`limit`.

### `GET /reports/{kode}` — user
200 `ReportDetail`. 404 bila tidak publik dan penonton bukan pelapor/admin.

### `POST /reports` — user
```json
{
  "type": "found",
  "name": "AirPods Pro Gen 2",
  "categoryId": 1,
  "colorCode": "putih",
  "colorOther": null,
  "locationId": 3,
  "locationText": "Meja area baca lantai 2",
  "occurredDate": "2025-10-12",
  "occurredTime": "09:40",
  "description": "Casing dan earbuds dalam kondisi baik.",
  "ciriKhusus": "Ukiran kecil M di bawah casing",
  "nomorSeri": null,
  "additionalInfo": null,
  "condition": "baik",
  "imageUploadId": 54
}
```
| Field | Aturan |
|---|---|
| `type` | wajib `lost` \| `found` |
| `name` | wajib 2–120 |
| `categoryId` | wajib, kategori aktif |
| `colorCode` | wajib, daftar tetap; `colorOther` wajib (1–40) bila `lainnya` |
| `locationId` | wajib; `locationText` opsional ≤ 200 |
| `occurredDate` | wajib, ≤ hari ini; `occurredTime` opsional `HH:mm` |
| `description` | wajib 5–2000 |
| `ciriKhusus` | **wajib untuk `found`** (dasar verifikasi klaim), opsional untuk `lost`; tidak publik |
| `condition` | wajib bila `found` |
| `imageUploadId` | wajib bila `found` (upload `purpose=report` milik penonton), opsional bila `lost` |

201 `ReportDetail` (`menunggu_verifikasi`). Efek: riwayat status, notifikasi `report`, matching langsung
dijalankan (hasil terlihat oleh pelapor bila laporan lawan terverifikasi; notifikasi ke pihak lawan setelah kedua
laporan terverifikasi — backend-design §5.1).

### `PATCH /reports/{kode}` — pelapor
Subset field `POST /reports` (kecuali `type`). 403 bukan pelapor · 409 status tidak bisa diedit. Memicu hitung ulang matching. 200 `ReportDetail`.

### `POST /reports/{kode}/cancel` — pelapor
`{ "reason": "Barang sudah ketemu sendiri" }` (opsional). 200 `ReportDetail` (`dibatalkan`).
409 bila sudah `menunggu_pertemuan` atau final. Efek: klaim terbuka → `dibatalkan` + notifikasi.

### `GET /reports/{kode}/history` — pelapor / admin
```json
{ "data": [ { "from": "menunggu_verifikasi", "fromLabel": "Menunggu Verifikasi", "to": "menunggu_klaim", "toLabel": "Menunggu Klaim", "by": "Admin Putri", "reason": null, "at": "2025-10-12T04:00:00Z" } ] }
```

### `GET /reports/{kode}/matches` — pelapor / admin

Flutter menggunakan endpoint ini pada detail laporan milik pengguna. Untuk
laporan hilang ditampilkan sisi `found`; untuk laporan temuan ditampilkan sisi
`lost`. Skor dan ambang mengikuti respons server. Feed umum tidak digunakan
sebagai pengganti hasil rekomendasi yang kosong.
List `Match` urut skor. **Pelapor** hanya melihat match yang: tidak `diabaikan`, skor ≥ `minScore`, dan laporan
**lawan** sudah terverifikasi & belum final — laporan miliknya sendiri boleh masih `menunggu_verifikasi`
(backend-design §5.1). **Admin** melihat semua (query opsional `status=baru|ditinjau|diabaikan`).
403 bila penonton bukan pelapor/admin; 404 bila laporan tidak terlihat.

### `GET /matches/{id}` — pelapor salah satu sisi / admin → `Match`
Aturan visibilitas sama dengan di atas; selain itu 404.

### `POST /reports/{kode}/flags` — user
`{ "reason": "Foto tidak sesuai dengan deskripsi" }` (10–1000). 201 `{ "data": { "id": 5, "status": "baru" } }`.
409 bila penonton masih punya flag `baru` untuk laporan yang sama; 404 bila laporan tidak terlihat.

### `GET /me/reports` — user → query `type` (`all`/`lost`/`found`), `status`. List `Report` termasuk non-publik.

### Simpanan
| Method | Path | Auth | Respons |
|---|---|---|---|
| GET | `/me/saved` | user | list `Report` |
| PUT | `/me/saved/{kode}` | user | `{ "data": { "saved": true } }` (idempoten) |
| DELETE | `/me/saved/{kode}` | user | `{ "data": { "saved": false } }` |

---

## 5. Klaim verifikasi kepemilikan

### `POST /reports/{kode}/claims` — user
"Ajukan Verifikasi Kepemilikan". `{kode}` harus laporan **found** yang publik.
```json
{
  "lostReportId": "TMU-2474",
  "proofText": "Saya kehilangan AirPods ini saat belajar di perpustakaan lantai 2 pada pagi hari.",
  "ciriAnswer": "Ada ukiran huruf M di bagian bawah casing",
  "proofUploadIds": [61]
}
```
| Field | Aturan |
|---|---|
| `proofText` | wajib 20–2000 — bukti/kronologi kepemilikan |
| `ciriAnswer` | wajib 3–1000 — jawaban ciri khusus barang |
| `proofUploadIds` | opsional, maks 3, upload `purpose=claim_proof` milik pengklaim |
| `lostReportId` | opsional, laporan lost milik pengklaim |

201 `{ "data": Claim }`.
Error: 403 klaim laporan sendiri · 403 akun admin (admin tidak mengajukan klaim) · 404 laporan tidak publik/bukan found · 409
`"Kamu sudah memiliki klaim yang sedang diproses untuk barang ini."` / `"Barang ini sedang dalam proses serah terima dengan pengklaim lain."` (ada klaim `disetujui`) / laporan final.
Efek: laporan `proses_verifikasi`; bila klaim terbuka > 1 → semua `disputed=true`, verifikator = admin;
notifikasi `claim` ke verifikator.

### `GET /me/claims` — user
Query `role` = `claimant` \| `holder` \| `all` (default), `status`. List `Claim`.

### `GET /claims/{kode}` — pengklaim / holder / admin → `Claim` (field sensitif sesuai tabel §1.8).

### `POST /claims/{kode}/approve` — verifikator
Penemu bila `verifier = penemu`; admin* bila `admin_titip` atau `disputed`.
```json
{ "note": "Ciri cocok dengan laporan." }
```
200:
```json
{ "data": { "claim": { "...": "Claim (disetujui, conversationId: \"12\")" }, "conversation": { "...": "Conversation" } } }
```
403 bukan verifikator / di luar wilayah · 409 bukan `menunggu_verifikasi` atau sudah ada klaim `disetujui`.
Efek: percakapan dibuat + pesan sistem; laporan `menunggu_pertemuan`; inventory `menunggu_pengambilan`;
notifikasi ke pengklaim (dan klaim tertahan diberi tahu sedang ditahan).

### `POST /claims/{kode}/reject` — verifikator
```json
{ "note": "Ciri yang disebutkan tidak sesuai." }
```
`note` wajib 5–500. 200 `Claim` (`ditolak`). Klaim yang sedang **ditahan** juga boleh ditolak. Bila sisa klaim terbuka tinggal 1 dan laporan bukan
`admin_titip`, `disputed` kembali `false` dan verifikator kembali ke penemu.

### `POST /claims/{kode}/cancel` — pengklaim
200 `Claim` (`dibatalkan`). Bila klaim sudah `disetujui`: percakapan → `ditutup` (read-only), serah terima
aktif → `dibatalkan`, klaim tertahan kembali ke antrian. 409 bila serah terima sudah `selesai`.

---

## 6. Chat

### `POST /reports/{kode}/contact` — Hubungi pelapor

Body `{ "relatedReportId": "TMU-1234" }`. Untuk menghubungi pelapor barang
hilang, `relatedReportId` wajib menunjuk laporan temuan milik pemanggil.
Untuk menghubungi pelapor barang temuan, laporan kehilangan milik pemanggil
boleh ditautkan. Penemu barang titipan adalah admin yang tercatat pada laporan.
Pada chat langsung yang belum tertaut, pemilik dapat mengirim `relatedReportId`
sebelum reservasi. Mengganti pasangan, menautkan sebagai pihak lain pada chat
lama, atau menautkan setelah reservasi menghasilkan 409. Tanpa ID, chat tetap
bisa dibuka. QR hanya menyelesaikan laporan yang ditautkan.
Aturan berlaku untuk akun aktif dan laporan publik.

Respons `201` → `Conversation`; `200` mengembalikan percakapan aktif yang
sudah dibuat untuk pemilik dan barang yang sama. Pengguna langsung bisa
mengirim pesan. Tidak ada isian bukti atau persetujuan klaim sebagai
prasyarat. Membuka chat atau mengusulkan jadwal tidak mereservasi barang.

Pemanggil memilih tanggal, waktu, dan titik temu. Konfirmasi pihak lain
mereservasi barang untuk satu transaksi. Pembatalan atau kedaluwarsa
melepas reservasi. Pemilik menunjukkan QR dan penemu memindainya. Pemindaian
yang berhasil menyelesaikan laporan terkait dan mengunci percakapan transaksi
tersebut. Jalur klaim lama tetap tersedia untuk kompatibilitas.

### Publikasi dan konfigurasi APK Maysha

- `POST /reports` dengan `publish: true` segera memublikasikan laporan valid.
  Foto tetap opsional untuk kehilangan dan wajib untuk temuan. Klien lama
  tanpa field `publish` tetap masuk antrean moderasi.
- `PATCH /admin/match-config` dengan `{ "minScore": 75 }` mengubah ambang
  rekomendasi untuk admin aktif. Bobot dan jendela tanggal tetap dikelola
  melalui `PUT` khusus super admin.

Percakapan lama dibuat sistem saat klaim disetujui. APK Maysha memakai
endpoint kontak langsung di atas.

### `GET /conversations` — user → list `Conversation` (query `status` opsional), urut `lastMessageAt` desc.
### `GET /conversations/{id}` — peserta → `Conversation` · 403 bukan peserta.

### `GET /conversations/{id}/messages` — peserta
Query `limit` (default 50, maks 100) dan salah satu dari:
- tanpa parameter → `limit` pesan terbaru;
- `before=<id>` → pesan lebih lama dari id itu (scroll ke atas); `hasMore` = masih ada yang lebih lama;
- `after=<id>` → pesan baru setelah id itu (**polling**); `hasMore` = masih ada yang lebih baru.
`before` + `after` bersamaan → 422. Urutan item selalu naik. Riwayat tetap bisa dibaca walau percakapan terkunci.
`{ "data": { "items": [Message], "hasMore": false } }`

### `POST /conversations/{id}/messages` — peserta
```json
{ "text": "Saya bisa ke Pos Satpam jam 13.00.", "attachmentUploadId": null }
```
`text` 1–2000 (boleh kosong bila ada lampiran `purpose=chat`). 201 `Message`.
**409** `{ "error": "Percakapan telah dikunci karena serah terima selesai." }` (atau `"…karena klaim dibatalkan."` untuk `ditutup`).
Lampiran (`attachmentUploadId`) harus milik pengirim dengan `purpose=chat` (private: hanya kedua peserta & admin yang
bisa membuka berkasnya). Notifikasi `chat` digabung: **paling banyak satu notifikasi belum dibaca per percakapan per
penerima**; pesan berikutnya memperbarui judul/isi/waktu notifikasi itu, bukan membuat baru.

### `POST /conversations/{id}/read` — peserta
`{ "lastMessageId": 3 }` → 204. 422 bila pesan bukan milik percakapan ini. Juga menandai notifikasi `chat`
percakapan ini sebagai dibaca.

---

## 7. Serah terima & QR

### `POST /conversations/{id}/handovers` — peserta
```json
{ "scheduledDate": "2025-10-12", "scheduledTime": "13:00", "meetingLocationId": 11, "note": "Saya memakai jaket biru." }
```
Tanggal+waktu di masa depan; `meetingLocationId` harus titik temu aktif; `note` ≤ 500.
201 `Handover` (`menunggu_konfirmasi`). 409 bila percakapan terkunci/ditutup atau sudah ada serah terima aktif.

### `GET /handovers/{kode}` — pihak terkait / admin → `Handover`

### `POST /handovers/{kode}/accept` — pihak yang tidak mengusulkan
200 `Handover` (`terjadwal`). 403 bila penonton pengusul · 409 bila tidak lagi `menunggu_konfirmasi` atau jadwalnya
sudah lewat.

### `POST /handovers/{kode}/reject` — pihak terkait
```json
{ "reason": "Saya ada kelas jam itu", "proposeNew": { "scheduledDate": "2025-10-13", "scheduledTime": "10:00", "meetingLocationId": 12 } }
```
Boleh untuk status `menunggu_konfirmasi` (tolak usulan) maupun `terjadwal` (batalkan jadwal). `proposeNew` opsional
→ yang lama `dibatalkan`, usulan baru `menunggu_konfirmasi` atas nama penolak. 200 `Handover` terbaru.

**Kedaluwarsa (lazy):** setiap endpoint serah terima/percakapan mengevaluasi dulu — `terjadwal` yang lewat jadwal
+ 24 jam tanpa pindai, dan `menunggu_konfirmasi` yang jadwalnya sudah lewat → `kedaluwarsa` (percakapan kembali
`aktif`, inventory kembali `menunggu_pengambilan`, pesan sistem di chat).

### `GET /handovers/{kode}/qr` — **pemilik** (`owner`)
Hanya saat `terjadwal`. Setiap panggilan me-rotasi token (token lama gugur). Berlaku 30 menit.
```json
{ "data": { "handoverId": "TRX-UNAIR-90241", "qrPayload": "temuunair:v1:TRX-UNAIR-90241:Q2ZsT0x…", "expiresAt": "2025-10-12T06:30:00Z", "item": { "id": "TMU-2481", "name": "AirPods Pro Gen 2" } } }
```
403 pihak lain (holder/admin) · 404 bukan pihak terkait · 409 bukan `terjadwal`. Format token: base64url 192 bit;
yang disimpan hanya SHA-256-nya (`qr_token_hash`).

### `POST /handovers/scan` — **penemu** (`holder`) atau admin* wilayah barang
```json
{ "qrPayload": "temuunair:v1:TRX-UNAIR-90241:Q2ZsT0x…", "handoverId": "TRX-UNAIR-90241" }
```
`handoverId` opsional: transaksi yang sedang dibuka pemindai; bila berbeda dengan isi QR → `wrong_transaction`.
200 `{ "data": { "handover": Handover, "conversationLocked": true } }`.

| `reason` | Arti |
|---|---|
| `invalid` | format salah, kode tidak dikenal, token tidak cocok (mis. QR lama setelah dirotasi), status bukan `terjadwal` |
| `expired` | QR lewat 30 menit, atau serah terima sudah `kedaluwarsa` |
| `used` | serah terima sudah `selesai` (pindai ulang / pindai bersamaan yang kalah) |
| `wrong_transaction` | QR milik transaksi lain dari yang sedang dibuka |

Otorisasi dicek **sebelum** validitas QR (pihak tak berhak selalu 403, tanpa mengetahui status QR). Pindai dijalankan
dalam satu transaksi dengan kunci baris (laporan → serah terima); dua pindai bersamaan → satu 200, satu 422 `used`.
422 `{ "error": "QR tidak valid", "details": { "reason": "expired" } }` — `invalid` \| `expired` \| `used` \| `wrong_transaction` (FE → `qr-error`).
403 pemindai bukan holder/admin wilayah. Efek: backend-design §5.3 langkah 7.

### `POST /handovers/{kode}/rating` — pemilik
`{ "rating": 5, "comment": "Cepat dan ramah" }` (1–5). 200 `Handover`. 409 belum selesai / sudah dinilai.

### `GET /me/handovers` — user → query `status`; list `Handover`.

---

## 8. Notifikasi

| Method | Path | Auth | Query | Respons |
|---|---|---|---|---|
| GET | `/notifications` | user | `type`, `unread=true` | list `AppNotification` |
| GET | `/notifications/unread-count` | user | — | `{ "data": { "count": 2 } }` |
| POST | `/notifications/{id}/read` | user | — | `{ "data": AppNotification }` |
| POST | `/notifications/read-all` | user | — | `{ "data": { "updated": 2 } }` |

---

## 9. Admin

Semua: role admin (403 untuk user). **Baca tidak dibatasi wilayah; ubah wajib `canManage`** (403
`"Di luar lokasi penugasan Anda."`). Setiap mutasi menulis `admin_activity_logs`.

### `GET /admin/dashboard` — admin
Query `scope` = `mine` (default, subtree lokasi penugasan; super admin selalu semua) \| `all`.
Wilayah dihitung dari lokasi simpan (barang fisik) atau lokasi kejadian. Definisi field:
`activeReports` = status terverifikasi & belum final; `returned` = laporan temuan `selesai`; `inventoryStored` =
inventory tersimpan/menunggu/dijadwalkan diambil; `claimsDisputed` = klaim terbuka bersengketa;
`matches.new` = match `baru` dengan skor ≥ minScore, `matches.needsReview` = match `baru` band `tinjau`;
`monthlyTrend` = 6 bulan terakhir menurut tanggal laporan dibuat (WIB); `incomingDeposits` = inventory `tersimpan`
diterima ≤ 7 hari atau belum punya kode simpan (maks. 5 item); `successRate` = `successHandoverRate` analitik 30 hari
(wilayah admin untuk scope mine); `recentActivity` = 5 log admin terakhir;
`tools.reportsNeedingAttention` = menunggu verifikasi + klaim yang diputuskan admin (titipan/sengketa) + flag `baru`.
```json
{
  "data": {
    "admin": { "name": "Admin Putri", "lokasiPenugasan": "Kampus B › Perpustakaan", "isSuperAdmin": false },
    "totals": { "reports": 136, "lost": 58, "found": 78, "activeReports": 42, "pendingVerification": 6, "inventoryStored": 96, "claimsPending": 7, "claimsDisputed": 3, "returned": 64, "users": 1238 },
    "successRate": { "value": 84, "deltaVsPrev": 6.2 },
    "matches": { "new": 5, "needsReview": 3 },
    "monthlyTrend": [ { "month": "2025-05", "label": "Mei", "lost": 9, "found": 12 } ],
    "incomingDeposits": { "count": 8, "items": [ "Report" ] },
    "recentActivity": [ { "description": "Memverifikasi laporan #TMU-2481", "by": "Admin Putri", "at": "2025-10-12T04:00:00Z" } ],
    "tools": { "reportsNeedingAttention": 42, "inventoryStored": 96, "registeredUsers": 1238, "matchMinScore": 75 }
  }
}
```

### `GET /admin/reports` — admin
Query: `type`, `q` (nama atau kode), `categoryId`, `colorCode`, `locationId`, `status`, `source`,
`scope` (`all` default \| `mine`), `dateFrom`, `dateTo`, `sort`, `page`, `limit`. List `Report` (+ `canManage`).

### `POST /admin/reports` — admin
```json
{
  "type": "found",
  "source": "admin_titip",
  "name": "Tas Ransel Navy",
  "categoryId": 5,
  "colorCode": "navy",
  "locationId": 4,
  "locationText": "Meja baca lantai 3",
  "occurredDate": "2025-10-12",
  "occurredTime": "16:10",
  "description": "Tas ransel navy berisi buku kuliah.",
  "ciriKhusus": "Gantungan kunci boneka beruang",
  "adminNotes": "Diserahkan satpam shift pagi",
  "imageUploadId": 70,
  "condition": "baik",
  "depositor": { "name": "Pak Budi (Satpam)", "nimNip": null, "phone": "081200000000" },
  "reporterNimNip": null,
  "storage": { "locationId": 7, "room": "R. 104", "cabinet": "Rak B", "storageCode": "B-14" }
}
```
| Field | Aturan |
|---|---|
| `source` | `user` (diinput admin atas nama pengguna) \| `admin_titip` |
| `reporterNimNip` | **wajib bila `source=user`**: akun pengguna yang melapor → `reporter_id`; `created_by_id` = admin |
| `storage` | wajib bila `admin_titip` (dan `type` harus `found`); `storage.locationId` harus `is_storage` dan dalam wilayah admin |
| `locationId` | wajib; untuk `source=user` harus dalam wilayah admin |
| `ciriKhusus` | kolom terpisah, wajib untuk `found` — tidak digabung ke `description` |
| `condition` | wajib bila `found` |

201 `{ "data": { "report": ReportDetail, "inventory": InventoryItem | null } }`.
Laporan admin langsung terverifikasi (`tersimpan_lnf` / `aktif` / `menunggu_klaim`). Satu transaksi DB (gagal di tengah
→ tidak ada data tersimpan). Error: 422 `type` bukan found untuk titipan / `storage` kosong / lokasi bukan tempat simpan
(`is_storage`) / `reporterNimNip` bukan akun pengguna aktif; 403 lokasi simpan (titipan) atau lokasi kejadian
(`source=user`) di luar wilayah. `source=user` → notifikasi `report` ke pengguna. Matching dijalankan setelah commit.

### `GET /admin/reports/{kode}` — admin → `ReportDetail` versi admin.

### `PATCH /admin/reports/{kode}` — admin*
```json
{ "name": "Tas Ransel Navy", "status": "aktif", "statusReason": "Koreksi status", "locationId": 4, "description": "…", "adminNotes": "…" }
```
Field laporan (seperti `POST /admin/reports`, kecuali `type`, `source`, `storage`, `reporterNimNip`) + `adminNotes`,
`depositor`, `status`, `statusReason`. Memindah `locationId` ke luar wilayah → 403 (kecuali super). 200 `ReportDetail`.

`status` manual hanya: status dasar laporan (`aktif` untuk hilang, `menunggu_klaim` untuk temuan pengguna,
`tersimpan_lnf` untuk titipan — selain itu 422) atau `dibatalkan`:
| Dari → ke | Hasil |
|---|---|
| `menunggu_verifikasi` → dasar | 409 (pakai `/verify`) |
| aktif/turunan → `dibatalkan` | wajib `statusReason`; 409 bila sudah ada klaim disetujui (`menunggu_pertemuan`/`terjadwal`); klaim terbuka ikut dibatalkan |
| `ditolak`/`dibatalkan` → dasar | buka kembali, wajib `statusReason`; status lalu dihitung ulang (bisa langsung `potensi_cocok`) |
| `selesai` → apa pun | 409 (tidak dapat dibuka kembali) |
| status turunan (`potensi_cocok` … `terjadwal`) → dasar | 409 (diatur sistem) |

### `POST /admin/reports/{kode}/verify` — admin*
200 `ReportDetail` (`aktif` / `menunggu_klaim`). 409 bila bukan `menunggu_verifikasi`. Memicu matching.

### `POST /admin/reports/{kode}/reject` — admin*
`{ "reason": "Foto tidak menunjukkan barang yang dilaporkan." }` (5–500). 200 `ReportDetail` (`ditolak`).
Boleh dari status `menunggu_verifikasi`, `aktif`, `menunggu_klaim`, `potensi_cocok`, `proses_verifikasi`
(selain itu 409). Klaim `menunggu_verifikasi` pada laporan itu ikut `dibatalkan` + notifikasi ke pengklaim.

### Inventory
| Method | Path | Auth | Keterangan |
|---|---|---|---|
| GET | `/admin/inventory` | admin | Query `q` (nama / INV / TMU), `status`, `categoryId`, `locationId` (lokasi simpan + turunan), `scope` (`all` default \| `mine`), `incoming=true` (`tersimpan` ≤ 7 hari atau tanpa kode simpan), `overdue=true` (`tersimpan` > 90 hari). List `InventoryItem` (+ `canManage`). |
| POST | `/admin/inventory` | admin* | Laporan found **pengguna** yang barangnya dibawa ke kantor: `{ "reportId": "TMU-2466", "condition": "baik", "storage": { "locationId": 7, "cabinet": "Lemari C", "storageCode": "C-02" } }` → 201 `InventoryItem`. 409 bila sudah ada inventory / bukan found. Verifikator klaim tetap penemu; admin wilayah boleh memindai QR saat pengambilan. |
| GET | `/admin/inventory/{kode}` | admin | `InventoryItem` + `report: Report` |
| PATCH | `/admin/inventory/{kode}` | admin* | `{ "condition": "rusak_ringan", "storage": {…}, "status": "selesai", "note": "…" }`. Status manual hanya `selesai` (tutup arsip, dari `sudah_diambil`) dan `tidak_aktif` (dari `tersimpan`, `note` wajib ≥ 5 karakter → laporan terkait `dibatalkan` + klaim terbuka ditutup). `sudah_diambil` hanya lewat serah terima → 409; status lain diatur alur klaim → 409. Pindah ke luar wilayah / lokasi bukan tempat simpan → 403 / 422. Setiap perubahan → `inventory_history` (`ubah_kondisi`/`pindah_lokasi`/`ubah_status`) + log admin. |
| GET | `/admin/inventory/{kode}/history` | admin | `[ { "action": "pindah_lokasi", "before": {…}, "after": {…}, "by": "Admin Putri", "note": "…", "at": "…" } ]` |

### `POST /admin/inventory/{kode}/retrieval` — admin* (cadangan tanpa QR)
```json
{ "claimId": "KLM-0007", "receiverNimNip": "042211533001", "identityVerified": true, "ownershipVerified": true, "note": "Pemilik tidak bisa membuka aplikasi; KTM dicek." }
```
| Field | Aturan |
|---|---|
| `claimId` | wajib, status `disetujui`, untuk laporan inventory ini |
| `receiverNimNip` | wajib, harus sama dengan NIM/NIP pengklaim |
| `identityVerified`, `ownershipVerified` | wajib `true` |
| `note` | wajib 5–500 (alasan tidak memakai QR) |

201 `{ "data": { "handover": Handover (method admin_manual, selesai), "inventory": InventoryItem (sudah_diambil) } }`.
409 bila sudah diambil/selesai/tidak aktif, atau klaim belum `disetujui`. 422 bila klaim tidak terkait barang ini
atau NIM/NIP berbeda. Serah terima aktif klaim itu dipakai bila ada; bila tidak, dibuat catatan serah terima baru
(`method: admin_manual`). Efek sama dengan pindai QR (klaim & laporan selesai, chat dikunci, klaim lain ditolak).

### Klaim (admin)
| Method | Path | Auth | Keterangan |
|---|---|---|---|
| GET | `/admin/claims` | admin | Query `status`, `disputed`, `reportId`, `scope` (`mine` default), `verifier`. List `Claim`. |
| POST | `/claims/{kode}/approve` · `/reject` | admin* | Sama dengan §5; admin hanya untuk `admin_titip` atau `disputed` (klaim biasa milik penemu → 403 `"Klaim ini diverifikasi oleh penemu."`) |

### Kategori
| Method | Path | Auth | Body | Respons |
|---|---|---|---|---|
| GET | `/admin/categories` | admin | — | list `Category` (termasuk nonaktif) |
| POST | `/admin/categories` | super | `{ "name": "Jam tangan", "sortOrder": 9 }` | 201 `Category`; slug dibentuk dari nama (`jam-tangan`) dan tidak berubah saat nama diganti; `sortOrder` default di atas kategori terakhir; 409 nama/slug duplikat |
| PATCH | `/admin/categories/{id}` | super | `{ "name": "…", "sortOrder": 3, "active": false }` | 200 `Category`. Tidak ada DELETE (laporan lama tetap merujuk). `Lainnya` tidak bisa dinonaktifkan (409). |

### Matching
| Method | Path | Auth | Body / Query | Respons |
|---|---|---|---|---|
| GET | `/admin/matches` | admin | `band`, `status`, `minScore`, `scope` (`all` default \| `mine`), `page`, `limit` | list `Match` (terbaru dihitung dulu) |
| PATCH | `/admin/matches/{id}` | admin* (berwenang atas salah satu laporan) | `{ "status": "baru" \| "ditinjau" \| "diabaikan" }` | `Match`; status turunan kedua laporan dihitung ulang; activity log |
| GET | `/admin/match-config` | admin | — | `MatchConfig` |
| PUT | `/admin/match-config` | super | `MatchConfig` tanpa `updated*` | `MatchConfig` + `recomputed` |

```json
{ "minScore": 75, "highScore": 85, "weights": { "semantic": 0.3, "attribute": 0.25, "visual": 0.2, "location": 0.15, "time": 0.1 }, "dateWindowDays": 60, "updatedBy": "Bambang Setiawan", "updatedAt": "2025-10-10T02:00:00Z" }
```
Validasi: `minScore` 50–95 (slider FE), `highScore` > `minScore` & ≤ 100, bobot 0–1, total 1 (±0,001),
`dateWindowDays` 1–365. Body PUT harus lengkap (strict). Bobot di atas hanya nilai awal seed, bukan bobot final
(README §7.4).

Setelah PUT, **semua** match dihitung ulang dalam transaksi yang sama (skor, band, status turunan, notifikasi untuk
pasangan yang kini memenuhi syarat dan belum pernah dinotifikasi). Respons menambah
`"recomputed": { "reports": 12, "matches": 30, "notified": 1, "statusChanges": 2 }`.
CLI setara: `npm run matches:recompute` (tanpa notifikasi; `-- --notify` untuk mengirim).

### Pengguna
| Method | Path | Auth | Body / Query | Respons |
|---|---|---|---|---|
| GET | `/admin/users` | admin | `q` (nama/NIM/NIP), `faculty`, `studyProgram`, `status`, `role` | list `AdminUserRow` |
| GET | `/admin/users/{id}` | admin | — | `AdminUserDetail` |
| POST | `/admin/users/{id}/status` | admin | `{ "status": "ditangguhkan", "reason": "Laporan palsu berulang" }` | `AdminUserDetail` |

`AdminUserRow`:
```json
{ "id": 3, "name": "Maysha Putri", "initials": "MP", "nimNip": "042211533001", "role": "user", "civitasType": "mahasiswa", "faculty": "Fakultas Sains dan Teknologi", "studyProgram": "Sistem Informasi", "status": "aktif", "statusLabel": "Aktif", "verified": true }
```
`AdminUserDetail` = row + `{ "counts": { "reports": 4, "found": 2, "claims": 1, "conversations": 1, "handoversCompleted": 1 }, "rating": 4.9, "recentActivity": [ { "text": "Melaporkan AirPods Pro Gen 2", "at": "…" } ], "lokasiPenugasan": null, "isSuperAdmin": false }`.
`AdminUserDetail` juga memuat `email`, `phone`, `statusReason`, `lastLoginAt` (kontak hanya di detail, tidak di daftar).
`rating` = rata-rata rating serah terima di mana pengguna menjadi pemegang barang (1 desimal) atau `null`.
`reason` wajib (≥ 5 karakter) selain `aktif`; `ditangguhkan`/`diblokir` menaikkan `token_version` (semua token lama
→ 401, login → 403). Mengubah status diri sendiri → 409; mengubah status akun admin lain tanpa super admin → 403.

### Analitik
`GET /admin/analytics?period=7d|30d|1y|semester|custom&from=&to=&locationId=` — admin
```json
{
  "data": {
    "period": { "from": "2025-09-12", "to": "2025-10-12", "label": "30 hari" },
    "totals": { "lost": 58, "found": 78, "returned": 64, "inventoryStored": 96 },
    "successHandoverRate": { "value": 84, "deltaVsPrev": 6.2 },
    "avgReturnDays": 2.8,
    "matchingEffectiveness": 91,
    "trend": [ { "bucket": "2025-10", "label": "Okt", "lost": 12, "found": 15 } ],
    "byCategory": [ { "category": "Elektronik", "count": 34 } ],
    "byLocation": [ { "location": "Kampus B", "count": 41 } ],
    "inventoryActivity": { "received": 20, "retrieved": 17 },
    "claims": { "submitted": 30, "approved": 22, "rejected": 6, "disputed": 3 },
    "matching": { "generated": 120, "high": 40, "review": 50, "low": 30, "leadingToHandover": 36 }
  }
}
```
**Periode** memakai **tanggal kejadian** laporan (`occurred_date`, WIB): `7d`/`30d`/`1y` = berakhir hari ini;
`semester` = semester berjalan (Ganjil Agustus–Januari, Genap Februari–Juli) sampai hari ini; `custom` wajib `from` &
`to` (`from ≤ to`, maks. 2 tahun) → selain itu 422. `locationId` = lokasi kejadian beserta turunannya.
**Laporan sah** = semua status kecuali `menunggu_verifikasi` dan `ditolak`.

| Field | Definisi |
|---|---|
| `totals.lost` / `found` | jumlah laporan sah per jenis |
| `totals.returned` | laporan temuan sah berstatus `selesai` |
| `totals.inventoryStored` | **snapshot saat ini** inventory tersimpan/menunggu/dijadwalkan diambil (filter lokasi = lokasi simpan), tidak dibatasi periode |
| `successHandoverRate.value` | `round(100 × returned ÷ found)`; `null` bila found = 0 |
| `successHandoverRate.deltaVsPrev` | `value` − `value` periode sebelumnya yang sama panjang (1 desimal); `null` bila salah satu `null` |
| `avgReturnDays` | rata-rata `handover.completed_at` − waktu kejadian laporan temuan (occurred_date + occurred_time, 12.00 bila kosong, WIB), hari, 1 desimal; `null` bila belum ada |
| `matchingEffectiveness` | `round(100 × serah terima selesai yang klaimnya punya match ≥ minScore ÷ semua serah terima selesai)`; `null` bila belum ada |
| `trend` | lost/found per hari (periode ≤ 31 hari, `bucket` `YYYY-MM-DD`, label `4 Mar`) atau per bulan (`YYYY-MM`, label `Mar`), termasuk bucket kosong |
| `byCategory` / `byLocation` | laporan sah per kategori / per lokasi kejadian (nama lokasi), urut terbanyak lalu nama |
| `inventoryActivity` | inventory dari laporan dalam periode: `received` semua, `retrieved` yang `sudah_diambil`/`selesai` |
| `claims` | klaim atas laporan temuan dalam periode: `submitted`, `approved` (disetujui/selesai), `rejected`, `disputed` |
| `matching` | match yang sisi temuannya dalam periode: `generated`, per band, `leadingToHandover` (dipakai klaim yang selesai) |

`GET /admin/analytics/export?format=pdf|xlsx&…` — sebelum diimplementasikan: **501** `{ "error": "Ekspor belum tersedia." }`.

### Log aktivitas
`GET /admin/activity-logs?adminId=me|all|{id}&action=&from=&to=&page=` — admin (default `me`). `from`/`to` = tanggal WIB.
Item juga memuat `entityType` dan `metadata` (mis. alasan, perubahan field).
```json
{ "data": { "items": [ { "id": 88, "admin": "Admin Putri", "action": "report.verify", "description": "Memverifikasi laporan #TMU-2481", "entityRef": "TMU-2481", "at": "2025-10-12T04:00:00Z" } ], "page": 1, "limit": 20, "total": 4 } }
```

### Flag konten
| Method | Path | Auth | Body | Respons |
|---|---|---|---|---|
| GET | `/admin/flags` | admin | query `status` | list flag |
| PATCH | `/admin/flags/{id}` | admin* (wilayah laporan yang dilaporkan) | `{ "status": "baru" \| "ditinjau" \| "ditolak" }` | flag; log admin |

Bentuk flag: `{ "id": 5, "status": "baru", "statusLabel": "Baru", "reason": "…", "report": Report, "reporter": { "name": "…", "nimNip": "…" }, "canManage": true, "createdAt": "…" }`.
`GET /admin/flags` query: `status`, `scope` (`all` default \| `mine`), `page`, `limit`.

---

## 10. Layanan AI (FastAPI)

Deployment tanpa paket Render berbayar memakai VPS yang sama untuk storage persisten.
`STORAGE_DRIVER=vps` mengaktifkan driver server-to-server `PUT/GET/DELETE {AI_SERVICE_URL}/files/{key}`
dengan Bearer service token yang sama. Maksimal 5 MB, key hex+ekstensi gambar, PUT create-only (409 bila ada),
404 untuk GET berkas hilang dan DELETE idempoten. Endpoint ini **tidak publik tanpa token**.
URL foto aplikasi tetap `/uploads/{key}` pada backend dengan aturan akses public/private semula.
Kegagalan VPS → 503, bukan fallback ke disk ephemeral Render. `local` hanya untuk server dengan disk persisten/development.

Implementasi FastAPI tersedia di [`../ai-service`](../ai-service) dan menggunakan YOLO + CLIP. Backend memanggilnya
**hanya bila `AI_SERVICE_URL` dan token minimal 32 karakter diisi**. URL tanpa token valid adalah kesalahan
konfigurasi, bukan mode aktif tanpa autentikasi. `AI_REQUIRED=true` menolak konfigurasi kosong saat predeploy
(`npm run config:check`). Semua panggilan: `POST`, JSON, header `Authorization: Bearer <AI_SERVICE_TOKEN>`.
Redirect layanan AI tidak diikuti. Timeout `/autofill`
**15 detik**; `/embed` tetap **5 detik** agar proses pembuatan/perubahan laporan tidak tertahan lama. Deploy layanan
dengan token wajib dan set nilai yang sama di backend.
Respons non-2xx, timeout, atau JSON yang tidak sesuai skema di bawah dianggap gagal → backend memakai fallback
(autofill `available:false`; matching leksikal, `visual: null`). Layanan AI **tidak** pernah menerima ciri khusus
atau nomor seri.

Gambar dikirim sebagai URL publik backend (`{APP_URL}/uploads/{fileKey}`, visibilitas `public`); layanan AI harus bisa
mengunduhnya (GET tanpa auth).

### `POST {AI_SERVICE_URL}/autofill`
Dipakai oleh dua alur: auto-fill form laporan (`POST /ai/autofill`) dan pencarian lewat foto
referensi (`POST /ai/search-by-photo`). Alur internal layanan AI yang diharapkan: **YOLO** memcrop
objek barang dari foto, lalu **CLIP** mengenali isi/ atribut crop tersebut.

Request:
```json
{ "imageUrl": "http://localhost:3000/uploads/7f3c9a1e.jpg" }
```
Response 200 (semua field opsional/nullable kecuali tipe):
```json
{ "name": "AirPods Pro Gen 2", "category": "Elektronik", "color": "white", "attributes": ["casing putih", "earbuds"], "description": "AirPods Pro putih dengan casing dan dua earbuds", "confidence": 0.82 }
```
| Field | Tipe | Catatan |
|---|---|---|
| `name` | string ≤ 120 \| null | Nama/jenis barang (hasil YOLO/klasifikasi) |
| `category` | string ≤ 60 \| null | Sebaiknya salah satu nama kategori di `GET /api/meta` (Elektronik, Dokumen, …) |
| `color` | string ≤ 40 \| null | Bebas (ID/EN); backend memetakan ke kode warna |
| `attributes` | string[] (≤ 20, masing-masing ≤ 60) | Atribut visual lain (hasil CLIP) |
| `description` | string ≤ 500 \| null | Deskripsi siap-cari hasil CLIP. Bila diberikan, dipakai apa adanya sebagai kueri pencarian foto referensi; bila tidak, backend menyusunnya dari `name` + `color` + `attributes`. |
| `confidence` | number 0–1 \| null | |

Implementasi default memakai ambang item dan warna masing-masing 0,5 (`AI_MIN_ITEM_CONFIDENCE`,
`AI_MIN_COLOR_CONFIDENCE`). Ini guard konservatif, **bukan probabilitas terkalibrasi**. Item tak yakin atau
kelas "Barang pribadi" menghasilkan nama/kategori/warna/deskripsi `null` dan atribut kosong. Prompt warna
spesifik objek; YOLO hanya memilih kelas barang, confidence ≥0,35 dan area ≥4%, selain itu memakai foto penuh.
Warna otomatis **nonaktif secara default** (`AI_SUGGEST_COLOR=false` di layanan AI); warna diisi manual.
`true` hanya untuk eksperimen sampai ada validasi data kampus, karena trial warna masih 3/6 benar.
Satu request inference per proses diterima; overload → 503 + `Retry-After: 1`, backend tetap fallback.
`GET /health` AI → 200 hanya jika model siap, selain itu 503 (tidak membutuhkan token).

### `POST {AI_SERVICE_URL}/embed`
Request (minimal salah satu terisi):
```json
{ "text": "AirPods Pro. AirPods Pro putih beserta case-nya tertinggal di meja baca.", "imageUrl": "http://localhost:3000/uploads/7f3c9a1e.jpg" }
```
Response 200:
```json
{ "textEmbedding": [0.012, -0.034, "…"], "imageEmbedding": [0.101, 0.007, "…"], "model": "text:paraphrase-multilingual-MiniLM-L12-v2;image:clip-vit-base-patch32" }
```
| Field | Tipe | Catatan |
|---|---|---|
| `textEmbedding` | number[] (8–4096) \| null | Embedding teks multibahasa (default 384 dimensi) |
| `imageEmbedding` | number[] (8–4096) \| null | Embedding gambar CLIP (default 512 dimensi) |
| `model` | string ≤ 100 | ID model teks dan gambar yang digunakan; disimpan di `reports.embedding_model` |

Backend menyimpan embedding di `reports.text_embedding` / `image_embedding` (dipanggil saat laporan dibuat/diubah)
dan memakai cosine similarity untuk komponen `semantic` (bila kedua laporan punya `textEmbedding`) dan `visual`.
Untuk perbandingan yang bermakna, kedua embedding pada satu komponen harus berasal dari model yang sama.
Mesin `rule-v2` membandingkan `embedding_model`; model berbeda → fallback leksikal dan visual diabaikan.
Visual juga diabaikan bila kategori berbeda atau kemiripan deskripsi <0,5. Vektor non-finite/nol/dimensi
berbeda ditolak. Saat laporan berubah, vektor lama dibuang; respons AI hanya disimpan bila snapshot
nama/deskripsi/foto belum berubah. Tidak memakai `ciri_khusus`/nomor seri.

---

## 11. Ringkasan endpoint

| # | Method | Path | Auth |
|---|---|---|---|
| 1 | POST | `/auth/login` | — |
| 2 | GET | `/auth/me` | user |
| 3 | POST | `/auth/logout` | user |
| 4 | GET / PATCH | `/me` | user |
| 5 | PATCH | `/me/settings` | user |
| 6 | GET | `/me/summary` | user |
| 7 | GET | `/meta` | user |
| 8 | POST | `/uploads` | user |
| 9 | GET | `/uploads/{fileKey}` *(di luar `/api`)* | — / pihak berwenang (private) |
| 10 | POST | `/ai/autofill` | user |
| 11 | GET / POST | `/reports` | user |
| 12 | GET | `/reports/recommendations` | user |
| 13 | GET / PATCH | `/reports/{kode}` | user · pelapor |
| 14 | POST | `/reports/{kode}/cancel` | pelapor |
| 15 | GET | `/reports/{kode}/history` | pelapor / admin |
| 16 | GET | `/reports/{kode}/matches` | pelapor / admin |
| 17 | POST | `/reports/{kode}/flags` | user |
| 18 | POST | `/reports/{kode}/claims` | user |
| 19 | GET | `/matches/{id}` | pihak terkait / admin |
| 20 | GET | `/me/reports` | user |
| 21 | GET · PUT · DELETE | `/me/saved` · `/me/saved/{kode}` | user |
| 22 | GET | `/me/claims` · `/claims/{kode}` | user / admin |
| 23 | POST | `/claims/{kode}/approve` · `/reject` | verifikator (penemu / admin*) |
| 24 | POST | `/claims/{kode}/cancel` | pengklaim |
| 25 | GET | `/conversations` · `/conversations/{id}` | peserta |
| 26 | GET / POST | `/conversations/{id}/messages` | peserta |
| 27 | POST | `/conversations/{id}/read` | peserta |
| 28 | POST | `/conversations/{id}/handovers` | peserta |
| 29 | GET | `/handovers/{kode}` | pihak terkait / admin |
| 30 | POST | `/handovers/{kode}/accept` · `/reject` | pihak terkait |
| 31 | GET | `/handovers/{kode}/qr` | pemilik |
| 32 | POST | `/handovers/scan` | penemu / admin* |
| 33 | POST | `/handovers/{kode}/rating` | pemilik |
| 34 | GET | `/me/handovers` | user |
| 35 | GET | `/notifications` · `/notifications/unread-count` | user |
| 36 | POST | `/notifications/{id}/read` · `/notifications/read-all` | user |
| 37 | GET | `/admin/dashboard` | admin |
| 38 | GET / POST | `/admin/reports` | admin |
| 39 | GET / PATCH | `/admin/reports/{kode}` | admin · admin* |
| 40 | POST | `/admin/reports/{kode}/verify` · `/reject` | admin* |
| 41 | GET / POST | `/admin/inventory` | admin · admin* |
| 42 | GET / PATCH | `/admin/inventory/{kode}` | admin · admin* |
| 43 | GET | `/admin/inventory/{kode}/history` | admin |
| 44 | POST | `/admin/inventory/{kode}/retrieval` | admin* |
| 45 | GET | `/admin/claims` | admin |
| 46 | GET / POST / PATCH | `/admin/categories` · `/admin/categories/{id}` | admin · super |
| 47 | GET / PATCH | `/admin/matches` · `/admin/matches/{id}` | admin · admin* |
| 48 | GET / PUT | `/admin/match-config` | admin · super |
| 49 | GET | `/admin/users` · `/admin/users/{id}` | admin |
| 50 | POST | `/admin/users/{id}/status` | admin |
| 51 | GET | `/admin/analytics` · `/admin/analytics/export` | admin |
| 52 | GET | `/admin/activity-logs` | admin |
| 53 | GET / PATCH | `/admin/flags` · `/admin/flags/{id}` | admin · admin* |
| 54 | GET | `/reports/search` | user |
| 55 | POST | `/ai/search-by-photo` | user |
