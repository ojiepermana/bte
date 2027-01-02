# 036 · Pengujian integrasi pada main

**AC1 sampai AC4 lulus lokal. AC5 masih terbuka.** Tester Sol 6.2 medium memeriksa 28 berkas terhadap 4fede55 pada HEAD 2ca91a0500ea2b2932e6cfe9aecf66d8b8e7fcf3. Hanya laporan review berubah sejak kode eab5165. Git diff --check bersih. Semua perintah akhir berikut keluar 0 pada macOS arm64, Blood 0.0.23, fixture sintetis, SQLite sementara privat dan port loopback dinamis.

## Tester setelah review

* python3 tools/check.py meluluskan 55/55 tes inti, pemeriksaan dan lint empat target, serta build kedua aplikasi dan probe.
* MINIO_BIN="$PWD/.blood/053/minio" python3 -Bu tests/macos/server_copy.py membuktikan AC1 untuk izin dan pencabutan tepat sebelum penandatanganan. AC2 memulihkan rewrite tanpa GET media dan menahan respons bertentangan lintas restart. AC3 memeriksa salin S3 sintetis bersyarat tanpa aliran isi. MinIO lokal menolak kombinasi UploadPartCopy dengan CRC32C penuh sehingga operasi tertahan sebelum finalisasi. AC4 meliputi hasil ambigu, veto, bukti keliru dan pemulihan tanpa publikasi ulang.
* python3 -Bu tests/macos/staging.py dan python3 -Bu tests/macos/executor.py lulus berurutan. Uji ini memeriksa kompatibilitas build, pembacaan GCS ke deskriptor pinjaman dan perintah probe setelah integrasi. Percobaan pertama staging saat pengembangan sempat gagal ketika dua build Blood berjalan bersamaan.

## Regresi Leader

Runner memakai Python -Bu dari root, BLOOD_NO_VERDICT_CACHE=1 dan direktori tests/macos. Pengujian dimulai pada kode gabungan sebelum commit dan dilanjutkan setelah review. Tidak ada perubahan kode selama rangkaian.

| Runner | Hasil |
|---|---|
| workspace.py | Dua klon HEAD 2ca91a0. Tiga kerusakan sintaks yang disengaja terdeteksi dan isolasi host serta inti lulus |
| verify_dependencies.py dan verify.py | Tiga tes dependensi, 61/61 tes workspace, 108 referensi probe ke inti, restart SQLite 101 dan 202, dua AX complete |
| gcs.py --large dan S3_LARGE=1 s3.py | GCS melanjutkan pada 4 GiB dan menyelesaikan sisa 9 byte dengan CRC32C cocok. Unggah multipart MinIO 4.294.967.297 byte, 513 bagian unik, satu finalisasi dan SHA256 cocok. Build kualifikasi S3 serta GCS dikompilasi tanpa akses layanan |
| source.py, source_network.py, control.py, reservations.py, journal.py | Pemulihan 9/13 bagian dari 100 MiB dengan satu unggahan SFTP dan satu versi S3. Veto, penjadwalan, persaingan dan jurnal 72/100 lulus |
| BTE_LARGE=1 local_copy.py | Perbandingan 4.294.967.299 byte, RSS puncak 13.172.736 byte |
| volumes.py, volume_operator.py, volume_network.py dan servers/loopback.py | APFS privat, dua pelepasan WebDAV, putus di 1 MiB dua arah tanpa mutasi, FTP, FTPS dan SFTP. Runner jaringan memakai prefix privat 015 |
| PYTHONPATH=. .blood/038/venv/bin/python -Bu tests/macos/p1/matrix.py dan p2.py | 7/7 kasus P1 termasuk Azurite. AC1 sampai AC4 lokal untuk Swift, SharePoint, Box dan MEGA |

Keberhasilan unggah multipart tidak mengualifikasi salin server. Akun uji nyata tetap diperlukan untuk setiap kombinasi layanan. Produksi tetap tertutup.

---

## Arsip pengujian sebelumnya

# 036 · Uji salin di server

**AC1 sampai AC4 lulus lokal. AC5 tetap terbuka.** Tester Sol medium memeriksa 24 berkas dari 8e349c5 sampai 28a530f. Kode sama dengan e686a46 yang disetujui reviewer. Leader menjalankan regresi pada kode tersebut. Pengujian memakai macOS arm64, Blood 0.0.23, Python 3.9 dan 3.12, Swift, Clang, SQLite privat, data sintetis dan port loopback dinamis.

## Pemeriksaan utama

Tester dan Leader menjalankan kedua perintah berikut dengan hasil 0. Gunakan MinIO RELEASE.2025-10-15T17-29-55Z di direktori privat.

```sh
python3 tools/check.py
MINIO_BIN="$PWD/.blood/036/minio" python3 -B tests/macos/server_copy.py
```

Inti luring meluluskan 49 tes. Keempat target lulus pemeriksaan dan lint. Kedua aplikasi dan probe berhasil dibangun.

| AC | Harapan dan hasil |
|---|---|
| AC1 | Nama sama, izin hilang dan perubahan profil atau revisi tertahan. Pencabutan hak salin saat penandatanganan menghasilkan nol finalisasi. Fixture GCS menghitung nol GET media. Relay S3 hanya mengizinkan GET daftar versi dan PUT tanpa badan. Tidak ada staging. |
| AC2 | Rewrite GCS melanjutkan token setelah SIGKILL dengan dua POST. Token siklik, balapan 412 dan respons tanpa kepastian tertahan. Pemeriksaan generasi, CRC32C, ukuran dan metadata menolak respons salah setelah restart. |
| AC3 | Fixture HTTP S3 menguji versi eksplisit, ETag, CRC32C penuh dan finalisasi bersyarat. Satu finalisasi per salinan berhasil. MinIO nyata di loopback mengembalikan 400 karena checksum bagian tidak ada. Kombinasi itu tertahan sebelum publikasi dan tetap tidak tersedia. |
| AC4 | Respons hilang dan XML galat dalam HTTP 200 memerlukan rekonsiliasi. Dua restart tidak mengulang publikasi. Veto setelah SIGKILL memblokir akses. Bukti salah untuk ukuran, checksum, versi, identitas operasi atau revisi tidak menghasilkan sukses. |
| AC5 | Belum diuji pada layanan nyata. Diperlukan akun uji dan bukti terpisah per kombinasi. |

## Regresi Leader

Perintah di bawah memakai Python dengan opsi -B dari root. Nama skrip relatif terhadap tests/macos. Untuk jaringan gunakan prefix Python privat dengan libcurl, AsyncSSH, WsgiDAV dan pyftpdlib sesuai panduan 015. Runner S3 memakai MINIO_BIN seperti di atas. Semua hasil akhir keluar 0.

| Runner | Hasil |
|---|---|
| BLOOD_NO_VERDICT_CACHE=1 python3 -Bu tests/macos/verify.py | 55/55 tes workspace, 93 referensi probe, pemulihan 101 dan 202, dua AX complete |
| workspace.py | Dua klon HEAD. Ketiga kesalahan sintaks yang disengaja terdeteksi, host lain dan inti tetap mandiri |
| gcs.py --large | Kedua konfigurasi dibangun. Lanjut pada 4 GiB, sisa 9 byte, CRC32C cocok |
| S3_LARGE=1 s3.py | Regresi unggah 018 di MinIO, 4.294.967.297 byte, 513 bagian unik, satu finalisasi, SHA256 cocok |
| source.py dan source_network.py | Pemulihan 9/13 bagian dari 100 MiB, satu unggahan SFTP dan satu versi S3. Jeda dan batal lulus |
| control.py, reservations.py, journal.py, verify_dependencies.py | Kendali, reservasi, jurnal 72/100 dan tiga tes dependensi. reservations.py sempat timeout 10 detik pada publish fill safe. Pengulangan terpisah tanpa perubahan meluluskan AC1 sampai AC4 |
| volumes.py, volume_operator.py dan volume_network.py | Citra APFS privat dan WebDAV loopback. Putus pada 1 MiB dua arah, dua pelepasan dan verifikasi sambung ulang |
| servers/loopback.py | FTP, FTPS, SFTP, gangguan dan pembatalan lokal |
| PYTHONPATH=. .blood/038/venv/bin/python -B tests/macos/p1/matrix.py | 7/7 kasus dengan Azurite lokal |
| BTE_LARGE=1 local_copy.py | 4.294.967.299 byte cocok, RSS puncak 12.271.616 byte |

Uji berkas besar memeriksa regresi jalur lama. Bukti keberhasilan salin server 036 berasal dari fixture protokol sintetis. Tidak ada klaim kualifikasi AWS, R2, GCS atau ekstensi SFTP.
