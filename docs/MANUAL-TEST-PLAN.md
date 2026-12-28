# Rencana Uji Manual Temu UNAIR — APK Fisik Android (Produksi &amp; Lokal)

**Versi dokumen:** 3.0  
**Tanggal:** 7 Desember 2026  
**Target:** APK release produksi yang merujuk ke **Render + VPS**, diuji pada HP Android fisik. Mode lokal disediakan sebagai fallback.

---

## 0. Identitas build yang diuji

**APK produksi (utama):**


| Item             | Nilai                                                                        |
| ---------------- | ---------------------------------------------------------------------------- |
| APK              | `E:\TemuUnair\build\app\outputs\flutter-apk\TemuUNAIR-production-render.apk` |
| Ukuran           | 82.364.250 byte (78,5 MB)                                                    |
| SHA-256          | `F2F39B631C7AD868534C520DD453EFB7A2F5DE7B53D5DA87A3D602C529395CC0`           |
| Nama aplikasi    | **Temu UNAIR**                                                               |
| Package          | `com.example.isit`                                                           |
| API base URL     | `https://temuunair-backend.onrender.com/api`                                 |
| Backend          | Next.js di **Render Free** (Singapura), production                           |
| Database         | PostgreSQL Render Free                                                       |
| AI &amp; storage | VPS `https://103-155-224-225.sslip.io` (YOLO/CLIP/MiniLM + `/files/{key}`)   |
| Tanggal build    | 7 Desember 2026, 12.08 WIB                                                   |


**APK lokal (fallback, opsional):**


| Item         | Nilai                                                                        |
| ------------ | ---------------------------------------------------------------------------- |
| APK          | `E:\TemuUnair\build\app\outputs\flutter-apk\TemuUNAIR-lokal-192.168.1.4.apk` |
| SHA-256      | `55273E544798C77B58ABC7822C4AD10423843C3B643C98038CBAAF797C5B1B6C`           |
| API base URL | `http://192.168.1.4:3000/api`                                                |


> **Penting:** APK produksi memakai HTTPS Render dan tidak terikat Wi-Fi lokal. Cukup HP punya internet. Render Free bisa *cold start* 30–60 detik pada request pertama. VPS menangani AI dan penyimpanan gambar; APK tidak memanggil VPS secara langsung.

> **Jangan reset database produksi.** Perintah `npm run db:reset` hanya untuk mode lokal. Data produksi saat ini berisi data demo (9 laporan, 4 inventory, 3 klaim, 2 serah terima).

### 0.1 Kriteria lulus

Uji dinyatakan **LULUS** jika:

1. Semua kasus prioritas **P0** berstatus PASS.
2. Tidak ada crash, layar putih, atau tombol utama yang tidak merespons.
3. Tidak ada angka hard-coded, data palsu, atau pesan sukses palsu.
4. Seluruh regresi **BUG-01 … BUG-18** pada Bagian 13 berstatus PASS.
5. AI benar-benar aktif: autofill mengembalikan saran, bukan sekadar tampilan kosong.
6. Alur utama bisa diselesaikan: laporan → klaim → chat → jadwal → QR/serah terima → inventory.

Kasus **P1** boleh gagal sementara dengan catatan, tetapi tidak boleh menghambat alur P0.

### 0.2 Cara memakai dokumen ini

- Kerjakan berurutan. Setiap kasus punya ID (mis. `B2`, `C3`, `H5`).
- Tandai `[x]` jika PASS, `[ ]` jika belum, dan tulis FAIL + bukti jika gagal.
- Ambil screenshot untuk setiap FAIL dan untuk bukti angka dashboard.
- Sebelum mulai, pilih mode: **Produksi** (Bagian 0.3) atau **Lokal** (Bagian 1). Untuk mode produksi, **jangan** menjalankan reset database.
- Uji normal dilakukan satu HP. Untuk QR dan chat dua arah, siapkan **dua HP** (atau satu HP + emulator).

### 0.3 Mode produksi (utama — APK Render + VPS)

**Tidak perlu Docker, backend lokal, atau satu Wi-Fi dengan PC.** HP hanya perlu internet.

1. Di browser HP, buka:
 `https://temuunair-backend.onrender.com/api/health`
 Harapan: `{"data":{"status":"ok","time":"..."}}`.
 Jika Render sedang *cold start*, tunggu 30–60 detik lalu refresh.
2. Opsional, cek VPS AI/storage:
 `https://103-155-224-225.sslip.io/health`
 Harapan: `{"ok":true,"ready":true}`.
 APK tidak memanggil URL ini secara langsung; Render yang meneruskan ke VPS.
3. Instal `TemuUNAIR-production-render.apk`, izinkan kamera/foto.
4. Login **Maysha** `042211533001` / `password123`, lalu jalankan **Smoke test Bagian 2**. Angka dashboard admin Putri saat ini sama dengan seed: 7 laporan, 6 aktif, 1 menunggu verifikasi, 4 inventory, 0 klaim, 5 pengguna.
5. **Jangan** menjalankan `npm run db:reset` ke produksi. Semua perubahan laporan/klaim/chat di produksi bersifat permanen. Gunakan akun demo dan hindari uji destruktif yang tidak ingin dipertahankan.
6. AI produksi sudah aktif: autofill dan pencarian foto memakai VPS. Panggilan pertama bisa lambat karena cold start Render + pemuatan model; tunggu hingga 60 detik.
7. Gambar memakai URL `https://temuunair-backend.onrender.com/uploads/...` yang dilayani dari storage VPS. Tidak ada cleartext/LAN.

**Catatan data produksi:**

- Saat dokumen ini dibuat, data produksi identik dengan seed: 9 laporan, 4 inventory, 3 klaim, 2 serah terima, 3 percakapan, match AirPods 93%, tumbler 94%, tas 95%.
- Jadwal serah terima seed (`TRX-UNAIR-90241` pukul 13.00 dan `TRX-UNAIR-90242` pukul 14.00 WIB, tanggal 7 Desember 2026) **tetap**. Jika pengujian dilakukan setelah jadwal lewat + masa tenggang, handover bisa **Kedaluwarsa**. Dalam kondisi itu, buat klaim/jadwal baru dari akun demo, atau gunakan alur admin tanpa QR; jangan menganggapnya bug.
- Jika data produksi sudah berubah karena pengujian lain, angka dashboard akan berbeda. Yang penting angka konsisten dengan daftar laporan/inventory, bukan angka hard-coded.

**Kapan memakai mode lokal?**

- Saat ingin mengulang dari data seed bersih (`npm run db:reset`).
- Saat internet/Render sedang down.
- Saat menguji perubahan kode backend yang belum di-deploy.
- Saat butuh dua perangkat di LAN tanpa kuota.

---

## 1. Persiapan mode lokal (fallback)

> Bagian ini **hanya** untuk APK lokal `TemuUNAIR-lokal-192.168.1.4.apk`. Jika memakai APK produksi, lewati Bagian 1.1–1.5 dan lanjut ke akun demo di 1.6.

### 1.1 Topologi

```
HP Android  ──Wi-Fi──┐
                     ├── PC Windows 192.168.1.4
PC lain (opsional) ──┘       ├── PostgreSQL :5433 (Docker)
                             ├── Backend Next.js :3000
                             └── AI service :8001 (hanya diakses backend)
```

Syarat:

- HP dan PC berada di **jaringan Wi-Fi yang sama**.
- Wi-Fi **tidak** mengaktifkan *client isolation* / *AP isolation*.
- VPN di HP **dimatikan**.
- IP PC `192.168.1.4` masih sama. Cek dengan `Get-NetIPAddress -AddressFamily IPv4`.
- Port 3000 bisa diakses dari HP.

### 1.2 Nyalakan layanan

Buka **PowerShell** di Windows.

#### a. Database

```powershell
docker ps --filter name=temuunair-db
docker exec temuunair-db psql -U temuunair -d temuunair -c "select 1"
```

Harapan: container `temuunair-db` berstatus `Up (healthy)` dan query mengembalikan `1`.

Jika belum jalan:

```powershell
cd E:\TemuUnair
$env:POSTGRES_PORT="5433"
docker compose up -d
```

#### b. Backend

```powershell
cd E:\TemuUnair\backend
$env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"
npx next start -H 0.0.0.0 -p 3000
```

Harapan di terminal: `Ready in ...` dan `Local: http://localhost:3000`.

> Jika muncul error build belum ada, jalankan sekali:
> `npm run build` (dengan `$env:DATABASE_URL` yang sama), lalu `npx next start -H 0.0.0.0 -p 3000`.

Cek dari PC:

```powershell
Invoke-WebRequest -Uri "http://192.168.1.4:3000/api/health" -UseBasicParsing
```

Harapan: `{"data":{"status":"ok","time":"..."}}`.

#### c. Layanan AI

Ambil nilai `AI_SERVICE_TOKEN` dari `E:\TemuUnair\backend\.env`, lalu:

```powershell
cd E:\TemuUnair\ai-service
$env:AI_SERVICE_TOKEN="<token-dari-backend-.env>"
$env:AI_ALLOWED_IMAGE_HOSTS="localhost,127.0.0.1,192.168.1.4"
$env:AI_ALLOW_HTTP_HOSTS="localhost,127.0.0.1,192.168.1.4,host.docker.internal"
$env:HF_HOME="E:\TemuUnair\.hf-cache"
$env:YOLO_CONFIG_DIR="E:\TemuUnair\.yolo-cache"
..\.venv-eval\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8001
```

Cek:

```powershell
Invoke-WebRequest -Uri "http://127.0.0.1:8001/health" -UseBasicParsing
```

Harapan: `{"ok":true,"ready":true}`.

Verifikasi integrasi backend → AI:

```powershell
cd E:\TemuUnair\backend
$env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"
npm run config:check
npm run ai:check
```

Harapan:

- `Konfigurasi valid. Storage: local. AI aktif ...`
- `AI siap: health, token, dan embedding teks 384-dim terverifikasi.`

> Model AI pertama kali dimuat bisa memakan waktu **±46 detik**. Saat menguji autofill/pencarian foto pertama kali, tunggu hingga 60 detik sebelum menyimpulkan gagal.

### 1.3 Firewall Windows

Jika HP tidak bisa membuka backend, jalankan PowerShell **sebagai Administrator**:

```powershell
New-NetFirewallRule -DisplayName "TemuUNAIR Backend 3000" `
  -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -Profile Private
```

Cek dari browser HP: buka `http://192.168.1.4:3000/api/health`. Harus muncul JSON, bukan halaman error.

Port 8001 **tidak perlu** dibuka ke HP; AI hanya diakses backend.

### 1.4 Pasang APK lokal di HP

1. Kirim `TemuUNAIR-lokal-192.168.1.4.apk` ke HP (USB, Google Drive, atau WhatsApp ke diri sendiri).
2. Buka file APK.
3. Izinkan **Instal aplikasi tidak dikenal** untuk aplikasi file manager/WhatsApp.
4. Instal dan buka aplikasi **Temu UNAIR**.
5. Saat diminta, izinkan **Kamera** dan **Foto/Media** (dibutuhkan untuk unggah foto dan scan QR).

### 1.5 Reset data demo (khusus mode lokal)

> **Jangan jalankan di produksi.** Langkah ini hanya untuk APK lokal dan database Docker lokal.

```powershell
cd E:\TemuUnair\backend
$env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"
npm run db:reset
```

Harapan keluaran:

```
Seed selesai: 7 akun, 9 laporan, 4 inventory, 3 klaim, 3 percakapan, 2 serah terima, 3 match (AirPods 93%, tumbler 94%, tas 95%).
```

> **Peringatan:** perintah ini menghapus seluruh data uji lokal. Reset juga menghapus laporan/klaim yang dibuat selama pengujian lokal.

### 1.6 Akun demo


| Nama               | NIM/NIP              | Password      | Peran         | Keterangan                                                     |
| ------------------ | -------------------- | ------------- | ------------- | -------------------------------------------------------------- |
| Putri Rahmawati    | `198806122019032001` | `admin12345`  | Admin L&amp;F | Penugasan **Kampus B**                                         |
| Bambang Setiawan   | `197905102005011002` | `admin12345`  | Super Admin   | Melihat semua wilayah                                          |
| Maysha Putri       | `042211533001`       | `password123` | Mahasiswa     | FST, Sistem Informasi                                          |
| Dimas Arya Pratama | `152211133002`       | `password123` | Mahasiswa     | Vokasi, Teknik Informatika                                     |
| Rani Nabila Putri  | `082211633003`       | `password123` | Mahasiswa     | FST, Biologi                                                   |
| Satria Wibowo      | `032211133004`       | `password123` | Mahasiswa     | FH, Ilmu Hukum                                                 |
| Andi Firmansyah    | `012211133047`       | `password123` | Mahasiswa     | Status **Ditangguhkan** (untuk uji negatif &amp; state kosong) |


Login admin memakai tab **Admin L&amp;F** di halaman login. Login pengguna memakai tab **Mahasiswa / Staf**.

### 1.7 Data seed yang menjadi patokan

#### Laporan (9)


| Kode     | Jenis  | Barang                            | Pelapor / sumber    | Status awal                       | Inventory             |
| -------- | ------ | --------------------------------- | ------------------- | --------------------------------- | --------------------- |
| TMU-2480 | Hilang | AirPods Pro                       | Maysha              | Menunggu Pertemuan                | —                     |
| TMU-2481 | Temuan | AirPods Pro Gen 2                 | Dimas               | Menunggu Pertemuan                | INV-091               |
| TMU-2474 | Hilang | Tumbler Stainless Biru            | Rani                | Menunggu Pertemuan                | —                     |
| TMU-2475 | Temuan | Tumbler Stainless Biru            | Maysha              | Menunggu Pertemuan                | — (target registrasi) |
| TMU-2466 | Temuan | Dompet Kartu Cokelat              | Admin titip (Putri) | Tersimpan di Lost &amp; Found     | INV-079               |
| TMU-2458 | Hilang | Tas Ransel Navy                   | Maysha              | Menemukan Potensi Kecocokan (95%) | —                     |
| TMU-2459 | Temuan | Tas Ransel Navy                   | Admin titip (Putri) | Menemukan Potensi Kecocokan (95%) | INV-082               |
| TMU-2449 | Temuan | Kartu Tanda Mahasiswa             | Satria              | Terjadwal                         | INV-088               |
| TMU-2490 | Hilang | Kunci Motor dengan Gantungan Biru | Dimas               | Menunggu Verifikasi               | —                     |


Kecocokan seed: **AirPods 93%**, **Tumbler 94%**, **Tas Ransel 95%**.

#### Klaim (3)


| Kode     | Barang temuan    | Pengklaim | Pemegang | Status    | Inventory           |
| -------- | ---------------- | --------- | -------- | --------- | ------------------- |
| KLM-0001 | TMU-2481 AirPods | Maysha    | Dimas    | Disetujui | INV-091             |
| KLM-0002 | TMU-2475 Tumbler | Rani      | Maysha   | Disetujui | — (tanpa inventory) |
| KLM-0003 | TMU-2449 KTM     | Maysha    | Satria   | Disetujui | INV-088             |


#### Inventory (4)


| Kode    | Laporan  | Status                    | Lokasi                                  |
| ------- | -------- | ------------------------- | --------------------------------------- |
| INV-091 | TMU-2481 | Menunggu Pengambilan      | Kantor L&amp;F Kampus B · Rak B B-12    |
| INV-079 | TMU-2466 | Tersimpan                 | Kantor L&amp;F Kampus B · Lemari C C-02 |
| INV-082 | TMU-2459 | Tersimpan                 | Kantor L&amp;F Kampus B · Rak B B-14    |
| INV-088 | TMU-2449 | Dijadwalkan untuk Diambil | Kantor L&amp;F FISIP · Lemari A A-04    |


#### Serah terima (2)


| Kode            | Klaim    | Pemilik | Pemegang | Status              | Jadwal / lokasi                 |
| --------------- | -------- | ------- | -------- | ------------------- | ------------------------------- |
| TRX-UNAIR-90241 | KLM-0001 | Maysha  | Dimas    | Menunggu Konfirmasi | 13.00 WIB · Pos Satpam Kampus B |
| TRX-UNAIR-90242 | KLM-0003 | Maysha  | Satria   | Terjadwal           | 14.00 WIB · Lobby FISIP         |


#### Percakapan (3)


| Percakapan      | Klaim    | Pesan awal                                  |
| --------------- | -------- | ------------------------------------------- |
| Maysha ↔ Dimas  | KLM-0001 | 3 pesan; 2 pesan Dimas belum dibaca Maysha  |
| Maysha ↔ Rani   | KLM-0002 | 3 pesan                                     |
| Maysha ↔ Satria | KLM-0003 | 3 pesan; 1 pesan Satria belum dibaca Maysha |


### 1.8 Cara mencatat hasil

Gunakan tabel ini (salin ke spreadsheet):


| ID  | Skenario                  | Prioritas | Hasil | Bukti | Catatan |
| --- | ------------------------- | --------- | ----- | ----- | ------- |
| A1  | Splash &amp; login tampil | P0        |       |       |         |
| …   | …                         | …         |       |       |         |


---

## 2. Smoke test 10 menit

Tujuan: memastikan build bisa dipakai sebelum uji detail.

- [x] **S1.** Buka aplikasi. Splash tampil, lalu halaman login dengan dua tab peran.
- [x] **S2.** Login **Maysha** (`042211533001` / `password123`). Muncul toast login berhasil dan beranda menyapa “Halo, Maysha”.
- [x] **S3.** Buka pencarian, ketik `AirPods`. Muncul **2 barang ditemukan** dengan skor **93%**: TMU-2481 (temuan) dan TMU-2480 (hilang).
- [x] **S4.** Buka TMU-2481. Detail tampil lengkap (gambar, nama, kategori, lokasi, status, skor).
- [x] **S5.** Profil → **Pusat bantuan** → buka artikel “Bagaimana skor kecocokan bekerja?”. Isi artikel tampil, bukan halaman kosong.
- [x] **S6.** Logout → login **Putri** (`198806122019032001` / `admin12345`, tab Admin L&amp;F). Dashboard admin terbuka.
- [x] **S7.** Dashboard Putri menampilkan angka nyata: **7 laporan**, **6 aktif**, **1 menunggu verifikasi**, **4 inventory**, **0 klaim**, **5 pengguna**.
- [x] **S8.** Buka **Tools Manajemen**: **1 memerlukan perhatian**, **4 barang tersimpan**, **5 pengguna terdaftar**, **ambang 75%**, **0 klaim menunggu**.

Jika salah satu S1–S8 gagal, **hentikan** dan perbaiki lingkungan/build sebelum melanjutkan.

---

## 3. Blok A — Autentikasi &amp; sesi

- [x] **A1. Tampilan login.**  

  **Langkah:** Buka aplikasi pertama kali.  
  **Harapan:** Splash → login. Terlihat logo, judul “Selamat Datang di Temu UNAIR!”, tab **Mahasiswa / Staf** dan **Admin L&amp;F**, field NIM/NIP, kata sandi, “Ingat saya”, tombol **Masuk**. Tidak ada overflow/teks terpotong.

- [x] **A2. Validasi input login.**  

  **Langkah:** Isi NIM `12345`, kata sandi `123`, tap **Masuk**.  
  **Harapan:** Pesan **“NIM/NIP minimal 6 karakter.”** dan tidak ada request login.

- [x] **A3. Password salah.**  

  **Langkah:** NIM `042211533001`, kata sandi `salah`, tap **Masuk**.  
  **Harapan:** Pesan **“Identitas atau kata sandi tidak sesuai. Coba kembali.”**

- [x] **A4. Akun ditangguhkan.**  

  **Langkah:** Login `012211133047` / `password123`.  
  **Harapan:** Pesan **“Akun ditangguhkan. Hubungi petugas Lost &amp; Found.”** dan tetap di halaman login.

- [x] **A5. Login pengguna valid.**  

  **Langkah:** Login Maysha.  
  **Harapan:** Masuk ke beranda; sapaan memakai nama depan; toast **“Login berhasil. Selamat datang, Maysha!”**

- [x] **A6. Ingat saya.**  

  **Langkah:** (a) Login Maysha dengan switch **Ingat saya** aktif (default). Tutup paksa aplikasi dari recent apps, buka lagi. (b) Logout, login lagi dengan switch **Ingat saya** dimatikan, lalu tutup paksa dan buka lagi.  
  **Harapan:** (a) langsung masuk beranda tanpa login. (b) kembali ke halaman login.

- [x] **A7. Logout.**  

  **Langkah:** Profil → **Keluar dari akun** → **Ya, keluar**.  
  **Harapan:** Konfirmasi “Keluar dari akun?”; setelah keluar kembali ke login; token lama tidak bisa dipakai.

- [x] **A8. Login admin &amp; pemisahan peran.**  

  **Langkah:** Pilih tab **Admin L&amp;F**, login Putri. Setelah masuk, cek bottom navigation.  
  **Harapan:** Masuk ke **Dashboard** admin, bukan beranda pengguna. Bottom nav: Dashboard, Tools Manajemen, Analitik, Profil. Tidak ada menu pengguna (Laporan Saya, Chat pribadi).

- [x] **A9. Super admin.**  

  **Langkah:** Logout, login Bambang (`197905102005011002` / `admin12345`) di tab Admin L&amp;F. Buka dashboard.  
  **Harapan:** Dashboard menampilkan cakupan semua wilayah: **9 laporan**, **8 aktif**, **1 menunggu verifikasi**, **4 inventory**, **0 klaim**, **5 pengguna**. Profil admin menampilkan nama dan NIP yang benar (label “Super Admin” tidak wajib muncul).

- [x] **A10. Sesi berakhir (opsional, P1 — khusus mode lokal).**  

  **Langkah:** Login Maysha di APK lokal. Hentikan backend lokal, lalu jalankan ulang dengan `JWT_SECRET` berbeda (minimal 32 karakter) dan DB yang sama. Dari aplikasi, buka halaman yang memicu request (mis. tarik refresh beranda/pencarian).  
  **Harapan:** Layar **“SESI BERAKHIR — Silakan masuk kembali”** dengan tombol **Masuk kembali**; tombol membuka login. Setelah selesai, kembalikan `JWT_SECRET` asli dan restart backend. Pada produksi Render, langkah ini tidak dilakukan karena akan memutus semua sesi pengguna.

---

## 4. Blok B — Beranda &amp; pencarian teks

- [x] **B1. Beranda pengguna.**  

  **Langkah:** Login Maysha, amati beranda.  
  **Harapan:** Sapaan “Halo, Maysha”; kartu **Laporan Saya** berisi jumlah laporan aktif; kartu **Kemungkinan Cocok**; daftar **Baru dilaporkan**; pencarian; tombol **Mode Pencari / Mode Penemu**. Tidak ada angka hard-coded.

- [x] **B2. Pencarian kata kunci.**  

  **Langkah:** Buka **Cari barang**, ketik `AirPods`, tekan cari. Ulangi untuk `Tumbler` dan `Tas Ransel`.  
  **Harapan:**
  - `AirPods` → 2 hasil, keduanya **93%** (TMU-2481 dan TMU-2480).
  - `Tumbler` → 2 hasil, keduanya **94%** (TMU-2475 dan TMU-2474).
  - `Tas Ransel` → 2 hasil, keduanya **95%** (TMU-2459 dan TMU-2458).
  - Hasil menampilkan nama, status, lokasi, dan badge skor.

- [x] **B3. Regresi skor nol (BUG-02).**  

  **Langkah:** Cari `zzzqqq` (atau kata acak lain).  
  **Harapan:** **“Belum ada hasil”**, jumlah hasil **0**. Tidak ada kartu dengan skor **0%** atau hasil tidak relevan yang dipaksakan tampil.

- [x] **B4. Filter pencarian.**  

  **Langkah:** Cari `Tas`, buka ikon filter. Pilih jenis **Ditemukan** → **Terapkan**. Ulangi dengan **Hilang**. Lalu **Reset filter**.  
  **Harapan:** Ditemukan → hanya **TMU-2459**; Hilang → hanya **TMU-2458**; reset → kembali 2 hasil. Filter kategori/lokasi juga mengubah hasil dan badge jumlah filter aktif muncul.

- [x] **B5. Urutan hasil.**  

  **Langkah:** Pada hasil pencarian, tap teks **Kecocokan** untuk mengubah ke **Terbaru**, lalu kembali.  
  **Harapan:** Label berubah dan urutan hasil berubah tanpa error.

- [x] **B6. Pencarian terbaru &amp; saran.**  

  **Langkah:** Kosongkan kolom pencarian. Lihat bagian **Pencarian terbaru** dan **Saran kata kunci**. Tap salah satu item; lalu tap **Hapus** pada pencarian terbaru.  
  **Harapan:** Item terbaru menjalankan ulang pencarian; **Hapus** membersihkan daftar; chip saran mengisi kolom dan mencari.

- [x] **B7. Notifikasi.**  

  **Langkah:** Dari header, buka ikon lonceng. Coba filter **Semua**, **Kecocokan**, **Pesan**, **Janji temu**.  
  **Harapan:** Daftar notifikasi seed tampil (kecocokan AirPods/Tas, pesan Dimas, jadwal KTM). Filter menyaring sesuai kategori; tidak ada daftar kosong yang rusak.

---

## 5. Blok C — Membuat, mengedit, membatalkan laporan

- [x] **C1. Pilihan jenis laporan.**  

  **Langkah:** Dari beranda, tap **Buat laporan**.  
  **Harapan:** Halaman **Buat laporan** dengan dua pilihan: **Barang hilang** dan **Barang ditemukan**, masing-masing memiliki deskripsi.

- [x] **C2. Laporan hilang + regresi BUG-01.**  

  **Langkah:**
  1. Pilih **Barang hilang**.
  2. Isi nama `Dompet Uji Hilang`, kategori `Dompet`, warna `Cokelat`.
  3. Tap **Lanjutkan**.
  4. Pilih lokasi `Perpustakaan Pusat`, tanggal hari ini, waktu sekarang, deskripsi minimal 10 karakter: `Dompet cokelat berisi kartu uji manual.`
  5. Tap **Lanjutkan** → halaman **Periksa laporanmu**.
  6. Tap **Kirim laporan**.  
  **Harapan:** Halaman sukses **“Laporan berhasil dibuat”**; tap **Lihat laporan saya** membuka tab **Hilang** di **Laporan Saya**, dan laporan baru terlihat di paling atas. Bukan tab Ditemukan, bukan laporan lama.

- [x] **C3. Laporan temuan + kamera/galeri + AI autofill.**  

  **Langkah:**
  1. Buat laporan → **Barang ditemukan**.
  2. Tap area foto. Bottom sheet harus menampilkan **Ambil foto**, **Pilih dari galeri**, **Batal**.
  3. Pilih **Pilih dari galeri** (atau **Ambil foto**; izinkan kamera).
  4. Tunggu proses unggah dan teks **“Menganalisis objek &amp; ciri visual...”**.
  5. Amati field nama/kategori yang terisi otomatis. Ubah bila perlu.
  6. Isi nama `Powerbank Uji`, kategori `Elektronik`, warna `Hitam`, kondisi `Baik`.
  7. Isi **Ciri khusus** `Ada stiker awan di bagian belakang.` (wajib untuk laporan temuan).
  8. **Lanjutkan** → lokasi `Perpustakaan Pusat`, tanggal/waktu, deskripsi `Powerbank hitam ditemukan di meja baca lantai dua.`
  9. **Lanjutkan** → **Kirim laporan** → **Lihat laporan saya**.  
  **Harapan:** Foto terunggah; AI mengisi saran (nama/kategori) dan saran bisa diedit; laporan tersimpan; tombol sukses membuka tab **Ditemukan**. Jika AI mati, muncul toast jujur “Layanan AI tidak tersedia; lengkapi detail manual.” dan laporan tetap bisa dikirim.

- [ ] **C4. Edit laporan yang benar (perbaikan baru).**  

  **Langkah:**
  1. Login Maysha → **Laporan Saya** → tab **Hilang**.
  2. Pada **TMU-2458 Tas Ransel Navy** (status potensi cocok), tap **Edit**.
  3. Halaman harus berjudul **Edit laporan** dan seluruh field terisi data lama (nama, kategori Tas, warna Navy, lokasi Perpustakaan Pusat, tanggal, waktu, deskripsi, ciri khusus).
  4. Ubah nama menjadi `Tas Ransel Navy (edit)` dan deskripsi menjadi `Tas ransel navy hasil edit manual.`
  5. **Lanjutkan** → **Lanjutkan** → tombol berubah menjadi **Simpan perubahan**.
  6. Tap **Simpan perubahan**.  
  **Harapan:** Kembali ke detail laporan dengan nama/deskripsi baru; toast **“Laporan diperbarui.”**; tidak membuat laporan duplikat. Setelah kembali ke **Laporan Saya**, data baru tetap ada. Pada laporan berstatus **Menunggu Pertemuan** (mis. TMU-2480), tombol **Edit** tidak boleh muncul.

- [ ] **C5. Batalkan laporan.**  

  **Langkah:** Buat laporan hilang baru (mis. `Barang Uji Batal`), lalu di **Laporan Saya** tap **Batalkan** → dialog **Batalkan laporan?** → **Ya, batalkan laporan**.  
  **Harapan:** Status berubah **Dibatalkan**; tombol Edit/Batalkan hilang; laporan tetap terlihat di riwayat.

- [ ] **C6. Validasi form.**  

  **Langkah:** Coba kirim laporan dengan field wajib kosong; isi deskripsi 9 karakter; kirim laporan temuan tanpa ciri khusus.  
  **Harapan:** Pesan **“Lengkapi semua kolom wajib sebelum melanjutkan.”** pada step yang salah; tidak ada request yang dikirim. Untuk temuan tanpa ciri, backend menolak dengan pesan **“Ciri khusus wajib untuk laporan temuan (dasar verifikasi klaim).”**

---

## 6. Blok D — Pencarian lewat foto (AI end-to-end)

- [ ] **D1. Masuk dari ikon kamera.**  

  **Langkah:** Buka **Cari barang** → tap ikon kamera di kanan kolom pencarian.  
  **Harapan:** Bottom sheet pilihan **Ambil foto** / **Pilih dari galeri** / **Batal**; bukan langsung membuka galeri.

- [ ] **D2. Analisis foto.**  

  **Langkah:** Pilih foto barang yang jelas (tas, botol, atau elektronik). Tunggu proses.  
  **Harapan:** Loader berjalan; jika AI siap, muncul deskripsi/saran dan daftar hasil. Jika tidak ada barang yang cocok, muncul **“Belum ada hasil”** — bukan hasil palsu. Proses pertama bisa ±46 detik.

- [ ] **D3. Foto tidak relevan.**  

  **Langkah:** Pilih foto pemandangan/acak.  
  **Harapan:** Hasil kosong atau relevan; tidak ada kartu skor 0% yang dipaksakan.

- [ ] **D4. Fallback AI mati.**  

  **Langkah:** Hentikan layanan AI, lalu coba pencarian foto.  
  **Harapan:** Toast **“Layanan AI belum tersedia. Coba pencarian kata kunci.”**; aplikasi tidak crash; pencarian teks tetap bekerja.

---

## 7. Blok E — Detail barang, simpan, laporkan

- [ ] **E1. Detail barang temuan.**  

  **Langkah:** Dari hasil `AirPods`, buka **TMU-2481**.  
  **Harapan:** Gambar, nama, kategori, warna, lokasi, tanggal, deskripsi, status **Menunggu Pertemuan**, skor **93%**, info pelapor, dan tombol aksi tampil. Tidak ada field sensitif (ciri khusus) untuk pengguna lain.

- [ ] **E2. Simpan barang.**  

  **Langkah:** Buka **TMU-2466 Dompet Kartu Cokelat** sebagai Rani, tap ikon **Simpan**. Buka Profil → **Barang tersimpan**.  
  **Harapan:** Toast tersimpan; barang muncul di daftar **Barang tersimpan**; tap membuka detail.

- [ ] **E3. Laporkan informasi — validasi (BUG-17).**  

  **Langkah:** Di detail TMU-2466, tap **Laporkan informasi**. Isi alasan `pendek` (5 karakter), tap **Kirim laporan**. Lalu isi alasan minimal 10 karakter.  
  **Harapan:** Alasan pendek → pesan **“Alasan minimal 10 karakter.”** dan tidak terkirim. Alasan valid → toast **“Laporan diterima dan akan ditinjau petugas.”**, kembali ke detail. (Catatan: peninjauan flag oleh admin saat ini hanya tersedia lewat API `/api/admin/flags`; belum ada layar admin khusus.)

- [ ] **E4. CTA klaim sesuai kondisi.**  

  **Langkah:** Buka TMU-2481 sebagai Maysha (sudah punya klaim disetujui); lalu buka TMU-2466 sebagai Rani (belum pernah klaim); lalu buka TMU-2481 sebagai Dimas (pelapor sendiri).  
  **Harapan:** Maysha melihat **Lihat status klaim**; Rani melihat **Ajukan Verifikasi Kepemilikan**; Dimas tidak melihat CTA klaim pada laporannya sendiri.

- [ ] **E5. Skor tampil konsisten.**  

  **Langkah:** Buka detail TMU-2481 dari hasil pencarian `AirPods`.  
  **Harapan:** Badge **93% cocok** (atau teks setara) tampil di detail dan konsisten dengan skor pada kartu hasil pencarian; bukan angka acak atau 0%.

---

## 8. Blok F — Klaim kepemilikan (2 akun + admin)

> Kasus F1–F3 mengubah data. Lakukan setelah blok lain yang membutuhkan seed, atau reset ulang setelahnya.

- [ ] **F1. Ajukan klaim.**  

  **Langkah:**
  1. Login **Rani** (`082211633003`).
  2. Cari `Dompet`, buka **TMU-2466** (barang titipan admin, belum ada klaim).
  3. Tap **Ajukan Verifikasi Kepemilikan**.
  4. Isi kronologi/bukti ≥20 karakter: `Dompet ini milik saya, ada kartu mahasiswa dan foto keluarga di dalamnya.`
  5. Isi ciri khusus ≥3 karakter: `Ada noda tinta biru di sudut kanan.`
  6. Tap **Kirim klaim**.  
  **Harapan:** Toast **“Klaim terkirim dan menunggu verifikasi.”**; status klaim **Menunggu Verifikasi**; tombol berubah menjadi **Lihat status klaim**. Klaim baru biasanya `KLM-0004`.

- [ ] **F2. Validasi tolak klaim (BUG-03).**  

  **Langkah:**
  1. Login **Putri** (admin Kampus B).
  2. Di dashboard, tap kartu **“1 klaim menunggu verifikasi”** (angka berubah dari 0 menjadi 1).
  3. Halaman **Antrian klaim** terbuka; buka klaim Rani.
  4. Tap **Tolak**. Dialog **Tolak klaim?** muncul.
  5. Isi alasan 4 karakter (`tidak`).  
  **Harapan:** Tombol **Tolak** di dialog **disabled** dan muncul teks **“Alasan minimal 5 karakter.”**
  6. Ubah alasan menjadi `Bukti kepemilikan belum cukup.` lalu tap **Tolak**.  
  **Harapan:** Toast **“Klaim ditolak.”**; status klaim menjadi **Ditolak**; alasan tersimpan.

- [ ] **F3. Setujui klaim.**  

  **Langkah:**
  1. Login **Satria**, buka **TMU-2459 Tas Ransel Navy** (titipan admin), ajukan klaim dengan bukti valid.
  2. Login **Putri** → dashboard → **Antrian klaim** → klaim Satria → **Setujui**.  
  **Harapan:** Toast **“Klaim disetujui dan percakapan dibuat.”**; status **Disetujui**; percakapan baru muncul di akun Satria; dashboard `claimsPending` kembali 0.

- [ ] **F4. Klaim ganda / klaim sendiri.**  

  **Langkah:** Setelah F1, buka lagi TMU-2466 sebagai Rani dan coba ajukan klaim kedua. Lalu buka TMU-2481 sebagai Dimas (pelapor).  
  **Harapan:** Rani tidak mendapat form klaim kedua (tombol berubah menjadi status klaim); Dimas tidak bisa mengklaim laporannya sendiri.

- [ ] **F5. Status &amp; alasan klaim terlihat.**  

  **Langkah:** Login Rani → Profil → **Klaim saya** (menu baru). Buka klaim yang ditolak.  
  **Harapan:** Klaim **KLM-0004** tampil **Ditolak** beserta alasan penolakan; klaim lain yang disetujui tampil **Disetujui**. Tidak ada crash.

---

## 9. Blok G — Chat &amp; lampiran

- [ ] **G1. Daftar percakapan.**  

  **Langkah:** Login Maysha → menu **Percakapan** (dari Profil atau ikon chat).  
  **Harapan:** Tiga percakapan seed (Dimas, Rani, Satria), preview pesan terakhir, waktu, dan badge belum dibaca (Dimas 2, Satria 1).

- [ ] **G2. Buka ruang chat.**  

  **Langkah:** Buka percakapan dengan Dimas.  
  **Harapan:** Tiga pesan seed tampil berurutan; safety notice; kolom kirim; header nama lawan bicara; status transaksi tampil.

- [ ] **G3. Kirim teks.**  

  **Langkah:** Kirim `Siap, saya ke Pos Satpam pukul 13.00.`  
  **Harapan:** Pesan muncul di kanan; status terkirim; input kembali kosong; tidak ada duplikasi.

- [ ] **G4. Lampiran foto — kamera/galeri (BUG-14).**  

  **Langkah:** Tap ikon gambar → pilih **Ambil foto** (izinkan kamera), lalu ulangi dengan **Pilih dari galeri**. Kirim salah satu foto.  
  **Harapan:** Bottom sheet berisi **Ambil foto** dan **Pilih dari galeri**; kamera benar-benar terbuka; foto terkirim sebagai bubble gambar; bukan selalu galeri.

- [ ] **G5. State kosong chat (BUG-18) + aktivasi akun.**  

  **Langkah:**
  1. Login **Putri** → **Manajemen Akun** → cari `Andi`.
  2. Buka **Andi Firmansyah** → **Aktifkan kembali**.
  3. Logout → login `012211133047` / `password123`.
  4. Buka menu **Percakapan**.  
  **Harapan:** Halaman kosong yang rapi: **“Belum ada pesan”** dan ajakan memulai percakapan — bukan layar putih/daftar rusak. Setelah selesai, login admin dan **Tangguhkan akun** Andi kembali.

- [ ] **G6. Chat terkunci setelah serah terima.**  

  **Langkah:** Setelah H5 selesai, buka kembali chat pasangan transaksi.  
  **Harapan:** Banner **“Serah terima telah selesai diverifikasi. Percakapan ini dikunci.”**; kolom kirim diganti tombol **Lihat detail serah terima**; tidak bisa mengirim pesan baru.

---

## 10. Blok H — Jadwal, QR, dan serah terima

> Siapkan **dua HP** untuk H4–H5: HP A login Maysha (pemilik), HP B login Dimas (pemegang). Keduanya harus di Wi-Fi yang sama.

- [ ] **H1. Ajukan jadwal baru dari chat (opsional, P2 — lakukan setelah I9).**  

  **Langkah:** Buka chat Maysha ↔ Rani (klaim tumbler). Tap **Ajukan serah terima**. Pilih tanggal, waktu, lokasi resmi. Kirim.  
  **Harapan:** Status **Menunggu Konfirmasi**; Rani menerima notifikasi dan melihat kartu jadwal; tidak ada error.  
  **Penting:** jangan lakukan sebelum **I9**, karena handover baru untuk KLM-0002 akan menghalangi uji pengambilan tanpa QR. Lakukan H1 paling akhir, lalu reset data.

- [ ] **H2. Ajukan jadwal ulang (BUG-04).**  

  **Langkah:** Login **Dimas**, buka chat dengan Maysha (TRX-UNAIR-90241). Pada kartu **Menunggu konfirmasi jadwal**, tap **Jadwal baru**. Pilih waktu baru, mis. 14.00, lokasi **Pos Satpam Kampus B**, lalu kirim.  
  **Harapan:** Form **Usulkan jadwal baru** terisi data lama; setelah kirim, status tetap **Menunggu Konfirmasi** dengan pengusul Dimas; toast sukses; tidak membuat transaksi duplikat.

- [ ] **H3. Setujui jadwal (BUG-04).**  

  **Langkah:** Login **Maysha**, buka chat dengan Dimas. Kartu jadwal harus menampilkan **Setujui**, **Jadwal baru**, **Tolak jadwal**. Tap **Setujui**.  
  **Harapan:** Toast **“Jadwal serah terima disetujui.”**; status berubah **Terjadwal**; tombol berubah menjadi **Tampilkan QR serah terima** untuk Maysha.

- [ ] **H4. Tampilkan QR.**  

  **Langkah:** Di HP A (Maysha), buka chat → **Tampilkan QR serah terima**.  
  **Harapan:** Halaman **QR serah terima** menampilkan badge **JADWAL DISETUJUI**, kode QR besar, ID transaksi, nama barang, tanggal/waktu/lokasi, dan tombol **Perbarui kode QR**. Tap **Perbarui kode QR** → QR berubah tanpa error.

- [ ] **H5. Pindai QR valid (end-to-end).**  

  **Langkah:** Di HP B (Dimas), buka chat → **Pindai QR pemilik** → arahkan kamera ke QR di HP A.  
  **Harapan:** QR terbaca; muncul konfirmasi/sukses; status serah terima **Selesai**; inventory **INV-091** menjadi **Sudah Diambil**; chat terkunci; riwayat serah terima menampilkan transaksi selesai. Jika kamera tidak bisa, gunakan dua perangkat; input manual tidak praktis untuk token QR.

- [ ] **H6. QR tidak valid (BUG-13).**  

  **Langkah:** **Lakukan sebelum H5.** Di HP B, buka scanner (sebelum transaksi selesai), gunakan input manual, isi `INVALIDTEST`, kirim.  
  **Harapan:** Halaman **“QR tidak valid”** dengan pesan dari server (mis. kode tidak dikenali/kedaluwarsa), tombol kembali; bukan layar kosong atau crash. Setelah itu lanjutkan H5 dengan QR valid.

- [ ] **H7. Serah terima tanpa QR lewat admin (BUG-09).**  

  **Langkah:** Lihat Bagian 11 kasus **I8–I9** (registrasi TMU-2475 lalu pengambilan KLM-0002).  
  **Harapan:** Form admin membuat handover **selesai** dan inventory **sudah\_diambil** tanpa QR; bukan sukses palsu.

---

## 11. Blok I — Admin

### I.1 Dashboard &amp; tools

- [ ] **I1. Dashboard Putri (BUG-06).**  

  **Harapan:** Dashboard menampilkan angka yang **konsisten dengan data saat ini**, bukan angka hard-coded.
  - **Baseline setelah reset (verifikasi di S7):** laporan **7** (3 hilang, 4 temuan), aktif **6**, menunggu verifikasi **1**, inventory tersimpan **4**, klaim menunggu **0**, pengguna **5**, tingkat keberhasilan **0%**.
  - **Setelah H5/uji lain:** jumlah kembali/selesai, inventory, dan klaim boleh berubah mengikuti aksi nyata. Yang penting angka cocok dengan daftar laporan/inventory/klaim, bukan tetap 42/96/1.238/75% palsu.
  - “Butuh perhatian” menampilkan jumlah klaim menunggu dan deposit fisik baru yang nyata (baseline: **0 klaim**, **2 deposit**).

- [ ] **I2. Dashboard super admin.**  

  **Harapan:** Cakupan seluruh wilayah. Baseline setelah reset: laporan **9** (4 hilang, 5 temuan), aktif **8**, menunggu verifikasi **1**, inventory **4**, pengguna **5**. Setelah ada aksi uji, angka menyesuaikan data; tidak ada angka statis.

- [ ] **I3. Tools Manajemen (BUG-06).**  

  **Harapan:** Empat kartu nyata: laporan perlu perhatian, barang tersimpan, klaim menunggu, pengguna terdaftar; ambang matching **75%**. Baseline setelah reset: **1**, **4**, **0**, **5**, **75%**. Setelah membuat laporan/deposit uji atau menyelesaikan serah terima, angka terkait ikut berubah — bukan hard-coded. Tap tiap kartu membuka layar yang sesuai.

### I.2 Manajemen laporan

- [ ] **I4. Pencarian &amp; filter (BUG-07).**  

  **Langkah:** Buka **Manajemen Laporan**. Cari `AirPods`; buka filter; pilih status **Menunggu Pertemuan**; pilih sumber **Dilaporkan Pengguna**; atur urutan; terapkan.  
  **Harapan:** Pencarian server-side mengembalikan 2 laporan AirPods. Filter status menyaring benar: baseline **4** laporan Menunggu Pertemuan; setelah H5, TMU-2481 menjadi **Selesai** sehingga jumlahnya berkurang — itu benar. Badge jumlah filter aktif muncul; **Reset** mengembalikan daftar penuh. Tidak ada hasil yang hanya difilter di layar.

- [ ] **I5. Detail &amp; verifikasi laporan.**  

  **Langkah:** Buka **TMU-2490** (Menunggu Verifikasi). Periksa detail, lalu gunakan aksi verifikasi/setujui bila tersedia.  
  **Harapan:** Data lengkap; aksi mengubah status dan mencatat aktivitas; tidak ada tombol palsu. (Jika ingin mempertahankan seed, lewati aksi destruktif dan catat P1.)

- [ ] **I6. Buat laporan admin (P1).**  

  **Langkah:** Dari Manajemen Laporan, tap **Buat laporan**. Pilih sumber **Dititipkan Langsung ke Admin**, jenis **Barang ditemukan**. Isi nama, kategori, warna, lokasi, tanggal/waktu, deskripsi, ciri khusus, kondisi, lokasi penyimpanan, nama/telepon penitip. Unggah foto via **Ambil foto/Pilih dari galeri**. Simpan.  
  **Harapan:** Toast **“Laporan admin berhasil dibuat.”**; laporan muncul di daftar dan dashboard/incoming; kode `TMU-` baru; foto tersimpan.

### I.3 Inventory

- [ ] **I7. Pencarian &amp; filter inventory (BUG-08).**  

  **Langkah:** Buka **Inventory**. Cari `AirPods`; filter status **Menunggu Pengambilan** (atau **Sudah Diambil** jika H5 sudah dijalankan); filter lokasi **Kantor Lost &amp; Found Kampus B**; coba toggle overdue.  
  **Harapan:** `AirPods` → INV-091. Status Menunggu Pengambilan → INV-091 (sebelum H5); setelah H5, INV-091 ada di **Sudah Diambil**. Lokasi Kampus B → INV-091, INV-079, INV-082 (sebelum I8 menambah INV-100). Badge filter aktif; reset mengembalikan daftar.

- [ ] **I8. Registrasi inventory dari TMU-2475 (BUG-09).**  

  **Langkah:**
  1. Dari Inventory, tap **Catat deposit baru** (satu-satunya pintu registrasi inventory).
  2. Isi kode laporan `TMU-2475` atau pilih dari daftar laporan temuan.
  3. Kondisi `Baik`.
  4. Lokasi penyimpanan `Kantor Lost & Found Kampus B`.
  5. Rak/kabinet `Rak Uji`, kode simpan `SMOKE-01`.
  6. Simpan.
  **Harapan:** Halaman sukses menampilkan kode inventory nyata (biasanya **INV-100** atau nomor berikutnya), bukan teks statis; inventory baru berstatus **Menunggu Pengambilan** dan terhubung ke TMU-2475.

- [ ] **I9. Pengambilan tanpa QR (BUG-09).**  

  **Langkah:**
  1. Buka **Manajemen Laporan** → **TMU-2475** → **Proses serah terima** (kode inventory baru dari I8, mis. INV-100, harus terisi otomatis).
  2. Kode klaim `KLM-0002`.
  3. NIM/NIP pengambil `082211633003` (Rani).
  4. Centang **Identitas sudah diverifikasi** dan **Kepemilikan sudah diverifikasi**.
  5. Catatan minimal 5 karakter: `Diserahkan langsung di kantor L&F.`
  6. Tap **Konfirmasi pengambilan**.  
  **Harapan:** Sukses nyata; inventory **Sudah Diambil**; handover baru (biasanya `TRX-UNAIR-90300`) berstatus **Selesai**; klaim KLM-0002 **Selesai**; laporan TMU-2475 selesai. Coba ulangi retrieval → ditolak (bukan sukses palsu).

- [ ] **I10. Validasi form pengambilan.**  

  **Langkah:** Kirim tanpa centang verifikasi; NIM 5 karakter; catatan 4 karakter; klaim yang belum disetujui.  
  **Harapan:** Pesan validasi jelas; tidak ada data tersimpan; error server ditampilkan apa adanya (mis. identitas tidak cocok).

- [ ] **I11. Detail &amp; riwayat inventory.**  

  **Langkah:** Buka INV-091 → lihat riwayat perpindahan/status.  
  **Harapan:** Riwayat tercatat (diterima, dipindah, dijadwalkan, diambil); data lokasi/kondisi benar; tidak ada entri palsu.

### I.4 Pengguna

- [ ] **I12. Pencarian &amp; filter pengguna (BUG-10).**  

  **Langkah:** Buka **Manajemen Akun**. Cari `Rani`; filter status **Ditangguhkan**; filter peran **Admin**.  
  **Harapan:** `Rani` → 1 hasil; Ditangguhkan → **Andi Firmansyah**; Admin → **Putri** dan **Bambang**; badge filter aktif; pencarian server-side.

- [ ] **I13. Detail &amp; status akun.**  

  **Langkah:** Buka Andi → **Aktifkan kembali** (dipakai di G5). Setelah selesai, **Tangguhkan akun** kembali.  
  **Harapan:** Status berubah dan tercatat di log aktivitas; login Andi mengikuti status terbaru.

### I.5 Konfigurasi &amp; monitoring

- [ ] **I14. Konfigurasi matching (BUG-11).**  

  **Langkah:** Buka **Konfigurasi matching**. Ubah minScore ke **80**, highScore ke **90**, geser bobot (total tidak 1,00) → tombol simpan disabled dan muncul **Normalisasi**; tap **Normalisasi** hingga total **1,00**; ubah jendela waktu; tap **Simpan konfigurasi**. Keluar-masuk layar.  
  **Harapan:** Semua field bisa diedit; total bobot tervalidasi; simpan sukses dan nilai bertahan setelah reload; bukan hanya minScore yang bisa diubah.

- [ ] **I15. Pengaturan admin (BUG-12).**  

  **Langkah:** Buka **Pengaturan admin**. Aktifkan **Ringkasan harian** dan **Autentikasi perangkat**. Tutup paksa aplikasi, buka lagi, masuk ke Pengaturan admin.  
  **Harapan:** Kedua switch tetap aktif (tersimpan per perangkat). Matikan kembali setelah uji.

- [ ] **I16. Log aktivitas.**  

  **Langkah:** Buka **Log aktivitas**.  
  **Harapan:** Log seed tampil: verifikasi TMU-2481 dan perubahan lokasi INV-082; aksi baru selama pengujian (klaim, inventory, status akun) ikut tercatat; tidak ada log palsu.

- [ ] **I17. Analitik.**  

  **Langkah:** Buka **Analitik**.  
  **Harapan:** Ringkasan 30 hari, tren, kategori/lokasi teratas, dan tingkat keberhasilan tampil; angka konsisten dengan data (bukan hard-coded); catatan “Ekspor laporan belum tersedia” hanya muncul jika memang belum ada endpoint.

- [ ] **I18. Flag konten (API-only).**  

  **Langkah:** Setelah E3, panggil `GET /api/admin/flags` dengan token admin (lewat curl/Postman).  
  **Harapan:** Flag baru muncul dengan alasan dan laporan terkait; `PATCH /api/admin/flags/{id}` dapat mengubah status `baru` → `ditinjau`/`ditolak`. Catat bahwa belum ada layar admin untuk fitur ini.

---

## 12. Blok J — Kasus negatif &amp; keamanan

- [ ] **J1. Injeksi pencarian.** Cari `' OR 1=1 --`. Harapan: hasil kosong atau normal, bukan seluruh database; tidak ada error 500.
- [ ] **J2. XSS/nama barang.** Buat laporan bernama `<script>alert(1)</script>` (lalu batalkan). Harapan: teks ditampilkan literal; tidak ada dialog/script yang berjalan.
- [ ] **J3. Otorisasi admin.** Dengan token Maysha, panggil `GET /api/admin/dashboard`. Harapan: **403** (bukan data admin).
- [ ] **J4. Unggah file salah.** Unggah file teks dengan ekstensi gambar melalui API. Harapan: ditolak validasi tipe file; tidak tersimpan.
- [ ] **J5. Klaim tidak sah.** Klaim laporan temuan milik sendiri; klaim ganda; klaim dengan bukti &lt;20 karakter. Harapan: ditolak dengan pesan jelas.
- [ ] **J6. Akun ditangguhkan.** Login Andi saat ditangguhkan. Harapan: **403 Akun ditangguhkan**.
- [ ] **J7. QR kedaluwarsa.** Tampilkan QR, tunggu melewati masa berlaku (atau pakai kode lama setelah transaksi selesai), pindai. Harapan: **QR tidak valid** dengan alasan; bukan sukses palsu.
- [ ] **J8. Sesi kedaluwarsa.** Lihat A10. Harapan: layar sesi berakhir, bukan crash.
- [ ] **J9. Admin di luar wilayah.** Login Putri (Kampus B), buka INV-088 (FISIP). Harapan: data boleh terlihat (jika diizinkan) tetapi aksi kelola ditolak/dibatasi; tidak bisa mengubah item di luar penugasan.
- [ ] **J10. Jaringan mati.** Matikan Wi-Fi HP, lakukan aksi. Harapan: pesan koneksi yang jujur; tidak ada data yang tampak tersimpan padahal gagal.

---

## 13. Regresi BUG-01 … BUG-18


| ID         | Skenario verifikasi                                                         | Harapan                                                                                              | Hasil |
| ---------- | --------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- | ----- |
| **BUG-01** | Buat laporan hilang baru → halaman sukses → **Lihat laporan saya**          | Membuka tab **Hilang** dan menampilkan laporan baru, bukan tab Ditemukan/laporan lama                |       |
| **BUG-02** | Cari kata acak `zzzqqq`                                                     | 0 hasil; tidak ada kartu skor 0%                                                                     |       |
| **BUG-03** | Dialog tolak klaim, isi alasan 4 karakter                                   | Tombol Tolak disabled; pesan minimal 5 karakter; alasan 5+ bisa dikirim                              |       |
| **BUG-04** | Kartu serah terima di chat pihak penerima                                   | Ada **Setujui**, **Jadwal baru**, **Tolak jadwal**; status berubah setelah aksi                      |       |
| **BUG-05** | Profil → Pusat bantuan → buka artikel                                       | Halaman artikel berisi judul + isi, bukan halaman generik kosong                                     |       |
| **BUG-06** | Dashboard &amp; Tools admin                                                 | Angka nyata sesuai data (7/6/1/4/0/5; tools 1/4/0/5/75%), bukan 42/96/1.238/75% palsu                |       |
| **BUG-07** | Manajemen laporan: cari &amp; filter                                        | Pencarian dan filter server-side bekerja; badge filter aktif; reset                                  |       |
| **BUG-08** | Inventory: cari &amp; filter                                                | Pencarian/filter status/kategori/lokasi/overdue bekerja dari UI                                      |       |
| **BUG-09** | Registrasi TMU-2475 &amp; retrieval KLM-0002                                | Data benar-benar tersimpan; kode INV nyata; status inventory/handover berubah                        |       |
| **BUG-10** | Manajemen akun: cari &amp; filter                                           | Pencarian server-side + filter status/peran bekerja                                                  |       |
| **BUG-11** | Konfigurasi matching                                                        | minScore, highScore, 5 bobot, dateWindow bisa diedit; total bobot divalidasi; simpan bertahan        |       |
| **BUG-12** | Pengaturan admin: ubah switch, restart app                                  | Preferensi bertahan per perangkat (shared\_preferences)                                              |       |
| **BUG-13** | QR invalid &amp; sesi berakhir                                              | Halaman **QR tidak valid** dan **SESI BERAKHIR** tampil, bukan route orphan                          |       |
| **BUG-14** | Semua pemilih foto (laporan, chat, admin)                                   | Bottom sheet menawarkan **Ambil foto** dan **Pilih dari galeri**; kamera benar-benar dipakai         |       |
| **BUG-15** | AI aktif: produksi lewat autofill/cari foto; lokal lewat `npm run ai:check` | Saran AI muncul; token/embedding valid (lokal); fallback jujur saat AI mati                          |       |
| **BUG-16** | Static check route `home`                                                   | `home` memakai `FigmaHome`; `UserHome` dead code tidak dirutekan dan tidak memengaruhi output        |       |
| **BUG-17** | Detail barang → **Laporkan informasi**                                      | Validasi ≥10 karakter; kirim sukses; flag tersimpan                                                  |       |
| **BUG-18** | Akun tanpa percakapan → menu Percakapan                                     | Empty state **“Belum ada pesan”**, bukan layar kosong                                                |       |
| **T-01**   | **Edit laporan** dari Laporan Saya                                          | Form **Edit laporan** terisi data lama; simpan memperbarui laporan yang sama, bukan membuat duplikat |       |
| **T-02**   | **Antrian klaim** admin                                                     | Dashboard → klaim → Setujui/Tolak bekerja; klaim baru terlihat; status berubah                       |       |


---

## 14. Troubleshooting

### Mode produksi (APK Render + VPS)

**HP tidak bisa membuka backend**

1. Pastikan HP punya internet dan VPN mati.
2. Buka browser HP: `https://temuunair-backend.onrender.com/api/health`.
3. Jika lama/putus: Render Free sedang *cold start*. Tunggu 30–60 detik, refresh.
4. Jika tetap gagal, cek status service di dashboard Render dan cek VPS:
 `https://103-155-224-225.sslip.io/health`.
5. APK produksi memakai HTTPS; tidak perlu firewall LAN, satu Wi-Fi, atau `usesCleartextTraffic`.

**Login gagal / data tidak muncul**

- Pastikan `https://temuunair-backend.onrender.com/api/health` sehat.
- Gunakan akun demo produksi (Bagian 1.6). Jangan menjalankan `db:reset` ke produksi.
- Logout lalu login ulang untuk menyegarkan cache.
- Jika akun ditangguhkan, gunakan akun lain atau aktifkan lewat admin.

**AI tidak tersedia**

- Cek `https://103-155-224-225.sslip.io/health` → `{"ok":true,"ready":true}`.
- Di dashboard Render, pastikan `AI_SERVICE_URL`, `AI_SERVICE_TOKEN`, `STORAGE_DRIVER=vps` terisi.
- Panggilan pertama bisa 60 detik (cold start + model). Jika tetap gagal, aplikasi harus menampilkan pesan jujur, bukan hasil palsu.
- Jangan membuka file VPS langsung tanpa token; gambar diakses lewat route `/uploads/{key}` milik Render.

**Gambar tidak tampil**

- URL gambar harus `https://temuunair-backend.onrender.com/uploads/...`.
- Cek VPS health dan environment Render `STORAGE_DRIVER=vps`.
- Buka URL gambar di browser HP; jika 401/404, cek storage/token VPS.
- Jangan mengharapkan file tersimpan di disk Render (ephemeral).

**QR tidak terbaca / handover kedaluwarsa**

- QR punya masa berlaku; tap **Perbarui kode QR**.
- Jadwal seed produksi terikat tanggal deploy. Jika sudah lewat masa tenggang, handover bisa **Kedaluwarsa**; buat klaim/jadwal baru atau gunakan alur admin tanpa QR.
- Hanya pemilik yang menampilkan QR; hanya pemegang yang memindai.

**Render cold start / lambat**

- Request pertama setelah idle bisa 30–60 detik. Ulangi setelah warm.
- Render Free 512 MB; AI berat sudah dipindah ke VPS. Jangan menjalankan AI di Render.

### Mode lokal (fallback)

**HP tidak bisa membuka backend lokal**

1. Pastikan HP &amp; PC di Wi-Fi yang sama; matikan VPN.
2. Buka `http://192.168.1.4:3000/api/health`.
3. Cek firewall (Bagian 1.3), IP Wi-Fi, dan *client isolation*.
4. Jika IP berubah, rebuild APK lokal dengan IP baru.

**Login/data lokal**

- Set `$env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"`.
- Jalankan `npm run db:reset` (hanya lokal), lalu coba lagi.

**AI lokal**

- `http://127.0.0.1:8001/health` harus ready.
- `npm run ai:check` harus sukses.
- `AI_ALLOWED_IMAGE_HOSTS`/`AI_ALLOW_HTTP_HOSTS` harus memuat `192.168.1.4`, `127.0.0.1`, `localhost`.

**Gambar lokal**

- URL `http://192.168.1.4:3000/uploads/...`; pastikan `APP_URL` dan `usesCleartextTraffic` benar.

**APK tidak bisa diinstal**

- Izinkan “Instal aplikasi tidak dikenal”.
- Bandingkan SHA-256; hapus versi lama jika signature berbeda.

**Backend lokal error “Build belum ada”**

```powershell
cd E:\TemuUnair\backend
$env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"
npm run build
npx next start -H 0.0.0.0 -p 3000
```

**Database auth gagal**

Gejala: `password authentication failed for user "temuunair"`.  
Penyebab: variabel global `DATABASE_URL` menunjuk port 5432.  
Solusi: set `$env:DATABASE_URL` ke port **5433** pada setiap terminal baru.

---

## 15. Reset &amp; pemulihan setelah pengujian

### Mode produksi (APK Render + VPS)

1. **Jangan** menjalankan `db:reset` ke database produksi.
2. Jika Andi diaktifkan selama uji, login admin → Manajemen Akun → **Tangguhkan akun** Andi.
3. Matikan switch **Ringkasan harian** dan **Autentikasi perangkat** jika diaktifkan.
4. Logout dari aplikasi atau hapus aplikasi dari HP.
5. Data laporan/klaim/chat yang dibuat selama uji produksi bersifat permanen. Jika ingin mengembalikan data demo, gunakan prosedur backup/reset database Render yang resmi (di luar dokumen ini), bukan `npm run db:reset` dari laptop.

### Mode lokal (fallback)

1. Reset data demo:
   ```powershell
    cd E:\TemuUnair\backend
    $env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"
    npm run db:reset
   ```
2. Jika Andi sudah diaktifkan, login admin → Manajemen Akun → **Tangguhkan akun** Andi.
3. Matikan switch **Ringkasan harian** dan **Autentikasi perangkat** jika diaktifkan.
4. Hapus aplikasi lokal dari HP atau logout.
5. Hentikan layanan jika selesai:
   - `Ctrl+C` pada terminal backend dan AI.
   - `docker compose down` (opsional; data tetap di volume).

---

## 16. Ringkasan hasil akhir


| Blok                        | Jumlah kasus | PASS | FAIL | Catatan |
| --------------------------- | ------------ | ---- | ---- | ------- |
| Smoke                       | 8            |      |      |         |
| A. Autentikasi              | 10           |      |      |         |
| B. Beranda &amp; pencarian  | 7            |      |      |         |
| C. Laporan                  | 6            |      |      |         |
| D. Pencarian foto           | 4            |      |      |         |
| E. Detail, simpan, flag     | 5            |      |      |         |
| F. Klaim                    | 5            |      |      |         |
| G. Chat                     | 6            |      |      |         |
| H. Jadwal &amp; QR          | 7            |      |      |         |
| I. Admin                    | 18           |      |      |         |
| J. Negatif/keamanan         | 10           |      |      |         |
| Regresi BUG-01…18 + T-01/02 | 20           |      |      |         |


**Kesimpulan penguji:**

```
Nama penguji : ______________________
Tanggal      : ______________________
Perangkat    : ______________________
Build/SHA    : F2F39B631C7AD868534C520DD453EFB7A2F5DE7B53D5DA87A3D602C529395CC0 (produksi)
APK lokal    : 55273E544798C77B58ABC7822C4AD10423843C3B643C98038CBAAF797C5B1B6C (fallback)
Hasil        : LULUS / LULUS DENGAN CATATAN / GAGAL
Catatan      : ____________________________________________________________
```

---

## Lampiran A — Perintah cepat

### Produksi (utama)

```powershell
# Backend Render
Invoke-WebRequest -Uri "https://temuunair-backend.onrender.com/api/health" -UseBasicParsing

# AI/storage VPS
Invoke-WebRequest -Uri "https://103-155-224-225.sslip.io/health" -UseBasicParsing
```

Tidak ada perintah start/reset untuk produksi dari laptop. Deploy backend dilakukan lewat Render (branch `main`).

### Lokal (fallback)

```powershell
# 1. Database
docker ps --filter name=temuunair-db

# 2. Backend
cd E:\TemuUnair\backend
$env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"
npx next start -H 0.0.0.0 -p 3000

# 3. AI (terminal terpisah)
cd E:\TemuUnair\ai-service
$env:AI_SERVICE_TOKEN="[[ORCA_RICH_MD:c861c3581136cd5c0d6078de3c61ed0d:inline-html:%3Ctoken-dari-backend-.env%3E]]"
$env:AI_ALLOWED_IMAGE_HOSTS="localhost,127.0.0.1,192.168.1.4"
$env:AI_ALLOW_HTTP_HOSTS="localhost,127.0.0.1,192.168.1.4,host.docker.internal"
$env:HF_HOME="E:\TemuUnair\.hf-cache"
$env:YOLO_CONFIG_DIR="E:\TemuUnair\.yolo-cache"
..\.venv-eval\Scripts\python.exe -m uvicorn main:app --host 0.0.0.0 --port 8001

# 4. Cek
Invoke-WebRequest -Uri "http://192.168.1.4:3000/api/health" -UseBasicParsing
Invoke-WebRequest -Uri "http://127.0.0.1:8001/health" -UseBasicParsing

# 5. Reset data (HANYA lokal)
cd E:\TemuUnair\backend
$env:DATABASE_URL="postgres://temuunair:temuunair@localhost:5433/temuunair"
npm run db:reset
```

## Lampiran B — Checklist bukti minimum

Simpan screenshot untuk:

- [ ] Dashboard admin Putri dan super admin (angka).
- [ ] Tools Manajemen (4 kartu).
- [ ] Hasil pencarian `AirPods` (2 hasil 93%).
- [ ] Pencarian `zzzqqq` (0 hasil).
- [ ] Halaman sukses laporan + tab Laporan Saya yang benar.
- [ ] Form **Edit laporan** terisi dan hasil simpan.
- [ ] Autofill AI berhasil (field terisi).
- [ ] Klaim baru + dialog tolak (tombol disabled).
- [ ] Antrian klaim admin.
- [ ] QR serah terima + layar QR tidak valid.
- [ ] Inventory INV-100 + retrieval KLM-0002 sukses.
- [ ] Chat kosong Andi.
- [ ] Konfigurasi matching total bobot 1,00.
- [ ] Pengaturan admin setelah restart.

