?# Temu UNAIR

> **Lost Today, Found Together.**
> Platform *Lost & Found* terpusat Universitas Airlangga: lapor barang hilang dan ditemukan, cari dan cocokkan barang lewat AI, chat dengan penemu/pemilik, verifikasi kepemilikan, lalu serah terima memakai QR.

Temu UNAIR dibuat untuk civitas akademika UNAIR (mahasiswa, dosen, dan tenaga kependidikan). Satu akun bisa berperan sebagai **pencari** (*seeker*, yang kehilangan barang) sekaligus **penemu** (*finder*, yang menemukan barang).

---

## Unduh APK — Android saja

| | |
|---|---|
| **Versi** | 1.0.2 (build 3) |
| **File APK** | **[TemuUNAIR-v1.0.2.apk](apk/TemuUNAIR-v1.0.2.apk)** — ±78 MB (78,2 MB) |
| **Tempat lain di repo ini** | Folder [`apk/`](apk/) di root repo, atau halaman [Releases terbaru](https://github.com/HanifIsya/TemuUNAIR/releases/latest) bila rilis sudah diunggah ke GitHub Releases |
| **SHA-256** | `3edfe34d5619c8bc2d988a85970c6f3ea52e50a3234857e2d15ea233bc4ceca6` |
| **Platform** | Android 7.0 (API 24) atau lebih baru |

**Penting — iPhone/iOS tidak bisa memakai APK ini.** File `.apk` hanya dapat dipasang di Android. iPhone membutuhkan aplikasi `.ipa` dari App Store/TestFlight, yang **belum tersedia**. Pengguna iPhone belum dapat menggunakan Temu UNAIR saat ini.

Unduh hanya dari tautan di atas (repo ini). Jangan memasang APK Temu UNAIR dari sumber lain.

### Syarat sebelum memasang

- **Android 7.0 atau lebih baru** (di bawah itu, instalasi akan ditolak). Cek di *Pengaturan → Tentang ponsel → Versi Android*.
- **Bukan iPhone/iOS** — lihat catatan di atas.
- **Koneksi internet aktif** — login, laporan, chat, dan foto barang semuanya melalui server, jadi aplikasi tidak berjalan offline.
- **Ruang kosong** — file APK ±78 MB; siapkan ruang yang lebih besar untuk instalasi dan foto.
- **Akun Temu UNAIR** — masuk dengan NIM/NIP dan kata sandi akun yang sudah terdaftar. Belum punya akun? Hubungi petugas/admin *Lost & Found* fakultas atau gedung Anda (akun admin hanya dapat dibuat admin, bukan registrasi publik).
- **Izin yang diminta aplikasi:** kamera (foto barang dan pindai QR serah terima) serta akses foto/galeri (memilih gambar barang). Izin diberikan saat fitur terkait dipakai.

### Cara memasang

1. Ketuk tautan **[TemuUNAIR-v1.0.2.apk](apk/TemuUNAIR-v1.0.2.apk)** di atas untuk mengunduh.
2. Buka file yang terunduh di panel notifikasi atau folder *Download*.
3. Bila Android memblokir instalasi dari browser/file manager, ketuk **Pengaturan/Izinkan** lalu aktifkan **“Izinkan dari sumber ini”** untuk aplikasi yang Anda pakai mengunduh/membuka file, kemudian kembali.
4. Ketuk **Instal**, tunggu hingga selesai, lalu ketuk **Buka**.
5. Masuk dengan **NIM/NIP + kata sandi**. *Seeker* diarahkan ke Beranda pengguna; akun admin diarahkan ke Dashboard admin.
6. Untuk memperbarui ke versi baru cukup unduh APK berikutnya dan instal menimpa versi lama (lihat catatan tanda tangan di bawah bila instalasi menimpa gagal).

### Bila gagal memasang

- **“Tidak dapat menginstal aplikasi” / error saat menguraikan paket** — umumnya versi Android di bawah 7.0 atau file terunduh tidak lengkap. Perbarui Android, hapus unduhan lalu unduh ulang, dan pastikan ruang kosong cukup.
- **File dibuka di iPhone dan tidak bisa dipasang** — itu memang batasannya: `.apk` tidak kompatibel dengan iOS. Gunakan perangkat Android.
- **Peringatan Play Protect** — APK ini dipasang langsung dari repo (bukan Play Store). Pastikan file berasal dari tautan README ini, lalu pilih **Instal tetap** bila Anda yakin.
- **Gagal masuk / loading terus** — periksa koneksi internet, lalu coba lagi; aplikasi membutuhkan akses ke server backend.

---

## Fitur utama

### Untuk pengguna (mahasiswa/dosen/tendik)

Navigasi utama: **Beranda · Laporan Saya · Buat Laporan · Chat · Profil**

- **Beranda & pencarian** — cari berdasarkan nama/kategori barang, warna, lokasi, tanggal, atau deskripsi bebas; ada filter dan rekomendasi barang yang mungkin cocok.
- **Buat laporan** — lapor *“Saya Kehilangan Barang”* atau *“Saya Menemukan Barang”* lengkap dengan foto, lokasi, tanggal/waktu, dan deskripsi. Foto untuk laporan penemuan dibantu **AI Smart Auto-Fill** (deteksi objek untuk menyarankan nama, kategori, dan warna dominan — hasilnya boleh Anda koreksi).
- **AI Smart Matching** — sistem mencocokkan laporan hilang dengan laporan ditemukan lewat kemiripan teks (semantik), atribut (kategori, warna, lokasi, waktu), dan kemiripan gambar (CLIP/YOLO di layanan AI). Skor matching hanyalah **rekomendasi**, bukan bukti kepemilikan.
- **Laporan Saya** — pantau status semua laporan Anda (menunggu verifikasi, aktif, ada potensi cocok, terjadwal, selesai, ditolak, dibatalkan).
- **Chat** — komunikasi dengan pihak lawan yang terikat pada konteks barang/transaksi tertentu; tersedia fitur *Atur Temu* untuk mengatur jadwal serah terima.
- **Serah terima QR** — setelah pertemuan disepakati, QR transaksi dibuat dan dipindai untuk menyelesaikan serah terima. Percakapan transaksi yang sudah selesai terkunci (read-only) **per percakapan**, bukan untuk semua chat.
- **Notifikasi & profil** — pemberitahuan status laporan/matching serta pengelolaan profil dan akun.

### Untuk admin/petugas Lost & Found

Navigasi utama: **Dashboard · Tools Manajemen · Analitik · Profil**

- **Dashboard** — ringkasan laporan, barang tersimpan, klaim menunggu verifikasi, dan barang yang berhasil dikembalikan.
- **Manajemen Laporan** — verifikasi/tolak laporan, ubah status, dan **Buat Laporan langsung** atas barang yang dititipkan ke admin (sekaligus tercatat sebagai inventory fisik, tanpa input dua kali).
- **Inventory** — kelola barang fisik yang tersimpan: lokasi penyimpanan, kondisi, status, dan riwayat pengambilan/serah terima.
- **Manajemen Akun** — daftar dan kelola akun pengguna sesuai kewenangan.
- **Analitik** — tren laporan, distribusi kategori/lokasi, efektivitas matching, dan rata-rata waktu pengembalian.
- **Konfigurasi matching** — admin dapat mengatur ambang skor minimum matching.

### Keamanan & privasi singkat

- Ciri khusus/nomor seri barang temuan **tidak ditampilkan ke publik** — hanya penemu dan admin yang berhak melihatnya.
- Lakukan serah terima di area publik kampus, periksa barang sebelum menerima, dan jangan pernah membagikan kata sandi/kode OTP kepada siapa pun.
- Panduan pemakaian lengkap: [Panduan Pengguna TemuUNAIR (PDF)](docs/Panduan%20Pengguna%20TemuUNAIR.pdf)

---

## Status saat ini & batasan

- **Android saja, belum di Play Store.** APK ini dipasang langsung (*sideload*) dari repo; belum ada versi iOS/iPhone maupun App Store.
- **Tanda tangan rilis masih kunci debug.** Konfigurasi rilis saat ini memakai *signing* debug (`android/app/build.gradle.kts`) sehingga APK dapat dipasang langsung, tetapi belum memenuhi syarat publikasi Play Store. Sebelum rilis publik, tim harus menyiapkan *keystore* rilis resmi.
- **Application ID masih bawaan template** (`com.example.isit`). Selama ID dan kunci tanda tangan tidak berubah, APK versi berikutnya dapat diinstal menimpa (*update*) tanpa menghapus data. Bila nanti ID/signing diganti untuk rilis resmi, pengguna harus mencopot versi lama terlebih dahulu sebelum memasang yang baru.
- **Membutuhkan server backend.** APK 1.0.0 terhubung ke API produksi `https://temuunair-backend.onrender.com/api` (bawaan `lib/app/api.dart`), jadi fitur hanya berfungsi saat internet dan server aktif.
- **Skor AI bersifat rekomendasi.** Verifikasi kepemilikan tetap dilakukan lewat proses klaim/verifikasi dan serah terima resmi.

---

## Untuk pengembang

### Struktur repo

| Path | Isi |
|---|---|
| `apk/` | APK rilis yang dapat diunduh langsung (tautan unduhan di atas) |
| `lib/` | Aplikasi Flutter (Dart) — `lib/main.dart`, `lib/app/`, `lib/screens/` |
| `backend/` | Backend Next.js 15 (App Router) + PostgreSQL — lihat [docs/backend-design.md](docs/backend-design.md) dan [docs/api-contract.md](docs/api-contract.md) |
| `ai-service/` | Layanan AI untuk deteksi objek (YOLO) dan kemiripan visual (CLIP) |
| `docs/` | Dokumen desain, kontrak API, dan panduan pengguna |

### Build APK sendiri

Syarat: Flutter stable (repo saat ini dibangun dengan Flutter 3.50.2 / Dart 3.14.2), Android SDK, dan JDK 17.

```bash
flutter pub get
flutter build apk --release --dart-define=API_BASE_URL=https://temuunair-backend.onrender.com/api
```

Hasil build berada di `build/app/outputs/flutter-apk/app-release.apk`.

### Cara merilis versi APK baru

Tempat unduh resmi yang ditautkan di README ini ada dua dan harus selalu sinkron: **(1)** file di folder `apk/` repo ini (sudah ada untuk v1.0.2: `apk/TemuUNAIR-v1.0.2.apk`), dan **(2)** aset di [GitHub Releases](https://github.com/HanifIsya/TemuUNAIR/releases/latest).

1. Naikkan `version` di `pubspec.yaml` (mis. `1.1.0+2`).
2. Build rilis seperti perintah di atas.
3. Salin hasilnya ke `apk/TemuUNAIR-v<versi>.apk`, hitung SHA-256-nya, lalu perbarui versi, ukuran, tautan, dan SHA-256 pada bagian “Unduh APK” di README ini.
4. Unggah juga APK yang sama sebagai aset GitHub Release agar tautan *Releases terbaru* selalu mengarah ke file yang sama:

   ```bash
   gh release create v1.1.0 apk/TemuUNAIR-v1.1.0.apk --title "Temu UNAIR v1.1.0" --notes "Catatan rilis ..."
   ```
