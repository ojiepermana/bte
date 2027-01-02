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
