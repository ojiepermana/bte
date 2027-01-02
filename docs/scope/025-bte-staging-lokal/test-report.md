# 025 · Pengujian integrasi pada main

Kode 901d9bb, [review](review-report.md#tinjauan-independen-integrasi-pada-901d9bb) dan tes akhir pada 52b400394fb0bfa2f38920a9ba3737d646159e73. Saat tester meminta pemeriksaan identitas, Leader membandingkan keluaran git rev-parse HEAD awal dan akhir, reflog, status dan tree hook d0cfd9a0c878fb599a774b969b27a6866ba3185c. Semuanya sesuai, diff terhadap 12e5d4d berisi 21 berkas dan git diff --check lulus. Sumber gabungan tetap sama sejak 901d9bb.

## Gate akhir

macOS Apple Silicon, fixture sintetis privat, port loopback dinamis. Seluruh perintah pada tabel keluar 0. Runner Python dijalankan dari root dengan opsi -Bu. Pengujian Blood, termasuk verify.py, menonaktifkan cache hasil dengan BLOOD_NO_VERDICT_CACHE=1.

| Pelaksana dan perintah | Hasil gabungan |
|---|---|
| Tester Sol 6.2 medium, python3 tools/check.py | Empat target lulus, inti 53/53, lint bersih |
| Tester, tests/macos/staging.py | Delapan kelompok. AC1 dan AC2 menahan 15 GB, memeriksa batas, klaim renggang serta dua proses. AC3 dan AC4 memulihkan satu GET media dan PUT pada 0 dan 8.388.608, menolak posisi mustahil dan bukti berubah. AC5 mempertahankan file asing, menutup dua tujuan setelah balasan hilang serta memulihkan arsip pemilik tanpa publikasi ulang |
| Tester, tests/macos/workspace.py | Dua klon HEAD bersih. Isolasi host dan inti tanpa UI lulus serta tiga kesalahan sintaks terdeteksi sesuai harapan |
| Leader, tests/macos/verify_dependencies.py dan verify.py | Tiga kelompok dependensi, 59/59 tes dieksekusi, bobot probe ke inti 105, SQLite 101 dan 202 bertahan saat restart serta dua AX complete |
| Leader, tests/macos/control.py, journal.py, reservations.py, source.py | Veto dan jadwal, pemulihan 72/100, persaingan pemilik dan penanganan sumber setelah interupsi lulus |
| Leader, tests/macos/executor.py dan p2.py | Empat pemeriksaan eksekutor 052 termasuk kehilangan balasan. Swift, SharePoint, Box dan MEGA meluluskan AC1 sampai AC4 lokal milik 053 |

## Regresi pada kode gabungan

Leader memulai rangkaian ini setelah kode gabungan terpasang sebelum commit 901d9bb. Kode tidak berubah selama rangkaian. Perintah menggunakan python3 -Bu di tests/macos serta lingkungan privat 015 untuk runner server dan WebDAV. MINIO_BIN menunjuk biner lokal yang tersedia di area uji 053.

* gcs.py --large melanjutkan di 4.294.967.296 untuk 4 GiB tambah 9 dengan CRC32C cocok. S3_LARGE=1 s3.py menyelesaikan 513 bagian unik dan satu finalisasi untuk 4.294.967.297 byte dengan SHA256 cocok.
* BTE_LARGE=1 local_copy.py membandingkan 4.294.967.299 byte dengan RSS puncak 12.140.544 byte. source_network.py memulihkan SFTP dan MinIO pada 72%, satu unggahan SFTP dan satu versi S3, termasuk jeda serta batal.
* servers/loopback.py meluluskan FTP, FTPS dan SFTP. volumes.py serta volume_operator.py memeriksa citra APFS privat, penolakan volume pengganti dan keutuhan file asing.
* volume_network.py melepas WebDAV dua kali dan memeriksa penyambungan kembali. Saat luring kedua arah tertahan pada 1 MiB tanpa mutasi. Semua regresi di atas keluar 0.

Layanan resmi dan perangkat eksternal 015, 018 dan 020 tetap di luar bukti ini. Catatan percobaan ulang dan jumlah tes di bagian berikut hanya berlaku untuk arsip.

---

## Arsip 025 · Pengujian staging lokal

Revisi e0e9ee1 pada main, kode 5bfd31b. macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6, Swift 6.4.4, Clang 21, SQLite 3.54.0. Data sintetis, direktori sementara privat dan port loopback dinamis. Tidak ada kredensial pribadi atau aktivasi produksi.

## Pengujian akhir

| Pemeriksaan | Hasil yang diamati | Keluar |
|---|---|---|
| BLOOD_NO_VERDICT_CACHE=1 python3 tools/check.py | Inti 51/51, kedua host dan workspace lulus | 0 |
| python3 -Bu tests/macos/staging.py | Semua skenario di bawah lulus | 0 |
| python3 -Bu tests/macos/workspace.py | Dua klon HEAD, isolasi host dan inti serta tiga kesalahan sintaks yang sengaja disisipkan terdeteksi | 0 |
| BLOOD_NO_VERDICT_CACHE=1 python3 -Bu tests/macos/verify.py | 57/57 dieksekusi, lint bersih, bobot referensi probe 92, inti tanpa dependensi. Kedua host pulih pada 101 dan 202, menolak basis rusak serta menyelesaikan AX | 0 |
| python3 -Bu untuk verify_dependencies.py, journal.py, control.py, reservations.py dan source.py di tests/macos | Tiga kelompok dependensi, 72/100 hanya tujuan tertunda, kendali, perebutan nama dan pemulihan setelah unlink lulus | 0 |

Tester baru Sol 6.2 medium menjalankan tiga baris pertama. Leader Astra menjalankan dua baris terakhir dan memeriksa diff terhadap 8e349c5. Semua proses uji yang sengaja dihentikan atau ditolak menghasilkan status yang diharapkan oleh runner.

## Bukti per kriteria

* AC1. [Uji Blood](../../../packages/bte/staging_tests.blood) menghitung 100 GB masuk dan 100 GB keluar untuk 12 file. Satu slot membutuhkan 20 GB, dua slot 34 GB. Hak berbeda memisahkan pembacaan. Baca ulang dan baca balik dihitung terpisah. Pada 15 GB bebas, probe tidak membuat klaim atau file dan tidak meminta media.
* AC2. Alokasi 6 dari 18 dengan margin 2 membutuhkan tambahan 14. File renggang tetap mengikat ruang. Proses kedua tertahan selama pembacaan. Ukuran kosong diterima, ukuran tak diketahui tanpa batas ditolak. Batas 100 dicadangkan sebelum membaca 9 byte. Respons berlebih dibatasi. Kegagalan simpan jurnal dan penghentian di tiga titik reservasi pulih dengan UUID sama, satu GET dan satu versi.
* AC3. Setelah SIGKILL sebelum pengakuan lokal, posisi server mustahil ditolak. Pada posisi sah, satu GET media, PUT mulai pada 0 lalu 8.388.608 dan satu versi. Metadata diperiksa ulang. Pembacaan yang putus sebelum bukti siap diulang. Balasan akhir hilang pada tujuan kedua menghasilkan tepat satu versi per tujuan tanpa menghubungi ulang tujuan pertama.
* AC4. Perubahan generasi, izin, akun, volume, ukuran, format jurnal, isi dengan panjang sama, inode, tautan dan bukti tertukar menahan operasi. File asing terjaga.
* AC5. Pembaca aktif serta publikasi ambigu menahan pembersihan. Penghentian setelah unlink dan setelah arsip dipulihkan. Jurnal aktif kembali kosong setelah 12 pemilik. Pemilik pertama dapat mengulang tanpa permintaan provider. Sumber tetap ada.

## Regresi tambahan

Perintah dari root memakai python3 -Bu di tests/macos. Runner server menggunakan Python 3.12 privat dengan libcurl, AsyncSSH, pyftpdlib dan WsgiDAV dari lingkungan 015. MINIO_BIN menunjuk biner lokal RELEASE.2025-10-15T17-29-55Z. Semua runner berikut selesai dengan kode 0. Pengujian dimulai saat pengembangan dan pada 4312ea9. Diff berikutnya hanya menyentuh koordinator staging, dua berkas uji khususnya dan dokumentasi. Seluruh perubahan koordinator diuji ulang pada e0e9ee1.

* gcs.py --large memulihkan 4 GiB tambah 9 byte di 4.294.967.296 dengan CRC32C cocok. S3_LARGE=1 s3.py memverifikasi 4.294.967.297 byte, 513 bagian unik dan satu finalisasi MinIO.
* source_network.py menguji SFTP dan MinIO pada 72% dengan jeda serta batal, satu unggahan SFTP dan satu versi S3. servers/loopback.py meluluskan FTP, FTPS dan SFTP termasuk pemulihan, kondisi akses dan penolakan identitas.
* volumes.py, volume_operator.py dan volume_network.py menguji citra APFS privat dan dua pelepasan WebDAV. Penggantian volume dan tautan tertahan. BTE_LARGE=1 local_copy.py membandingkan 4.294.967.299 byte dengan RSS puncak 13.090.816 byte.
* Percobaan pertama volume_operator.py dan local_copy.py melewati batas 45 dan 30 detik. volume_network.py belum menemukan wsgidav di PATH. Pengulangan dengan batas waktu asli dan PATH dependensi privat lulus. Tidak ada perubahan pada ketiga runner.

Bukti ini mencakup koordinator lokal. TF08 sampai TF10 dan TF18 pada produk BTFS, kualifikasi perangkat 015 serta layanan 018 dan 020 masih mengikuti scope masing masing.
