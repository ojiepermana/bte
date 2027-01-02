# 037 · Uji lokal

## Integrasi pada main 407ef69

macOS arm64, Blood 0.0.23, data sintetis, SQLite privat dan port dinamis. Semua perintah berikut keluar 0. Kode inti sama dengan b3fb440. Tester Sol 6.2 medium memeriksa gabungan sesudah review.

* BLOOD_NO_VERDICT_CACHE=1 python3 tools/check.py meluluskan keempat target dan lint. Inti 66/66 mencakup 11 uji AC1 sampai AC4 pada relay dan dua uji salin server 036.
* python3 -Bu tests/macos/workspace.py memeriksa dua salinan HEAD bersih. Isolasi kedua host, inti mandiri dan tiga penolakan sintaks disengaja sesuai harapan.
* git diff --check 462b057..407ef69 bersih.

### Regresi Leader pada kode gabungan

Rangkaian dimulai setelah pencocokan blob sebelum commit kode dan selesai setelah review. Runner memakai python3 -Bu tests/macos dengan BLOOD_NO_VERDICT_CACHE=1 dan MINIO_BIN dari .blood/053/minio.

| Skrip | Hasil |
|---|---|
| verify_dependencies.py dan verify.py | Tiga tes dependensi, 72/72 uji workspace, 108 referensi probe ke inti, restart 101 dan 202, dua AX complete |
| control.py, journal.py, reservations.py, source.py dan executor.py | Kendali, posisi 72/100, konflik pemilik, proteksi sumber dan rute eksklusif setelah restart |
| p2.py, staging.py dan local_copy.py | Empat adapter lokal, satu GET staging lalu PUT pada 0 dan 8.388.608, penolakan revisi berubah |
| server_copy.py | GCS tanpa GET media, S3 sintetis tanpa isi objek. Kombinasi CRC32C yang tidak didukung MinIO tertahan sebelum publikasi |
| gcs.py, s3.py dan locations.py --minio | Pemulihan unggah, konflik versi, verifikasi SHA256, benturan prefix BTFS dan penolakan generasi basi |

Dengan .blood/022/deps/bin/python -Bu, source_network.py memulihkan 9 dari 13 bagian, satu unggahan SFTP dan satu versi S3. servers/loopback.py --btfs memulihkan aliran FTP, FTPS dan SFTP. Ini regresi adapter lama. Bukti 037 berasal dari adapter byte sintetis dalam memori. Kualifikasi eksternal tetap terbuka.

## Riwayat arsip 8d0d10e

macOS 27.3.1 arm64, Blood 0.0.23, fixture sintetis, SQLite privat dan port loopback dinamis. Revisi yang disetujui adalah 527ec8072c06a4045a47a9a56fcbb045c0c299cf.

## Kriteria penerimaan

| AC | Hasil yang diharapkan dan diamati |
|---|---|
| 1 | Ukuran 60 menghasilkan 60 masuk, 60 keluar, dua koneksi dan nol staging. open_relay menolak identitas invalid, izin habis, konflik, ruang kurang, ukuran tak diketahui dan rute yang salah. |
| 2 | Saat 100 penulisan tidak maju, satu pembacaan cukup. Satu blok 16 MiB terkuras sebelum membaca byte berikutnya. Baca nol bisa diulang. Panjang invalid dan luapan menghentikan aliran. |
| 3 | Setelah putus baca dan hilang balasan, posisi bersama 3 dalam rentang 2 sampai 4 memulihkan isi delapan byte persis. Lalu lintas 15 masuk, 9 keluar dan progres 8. Dua kali putus menolak bukti lama dan campuran. Kedua pilihan memerlukan persetujuan. |
| 4 | Isi kosong dan balasan terakhir yang hilang berakhir pada Sent tanpa publikasi atau hasil terverifikasi di jurnal. |

## Regresi Leader

Semua skrip berikut dijalankan dengan python3 -Bu dari tests/macos melalui path relatif terhadap root, BLOOD_NO_VERDICT_CACHE=1 dan keluar 0. Pada 527ec80, verify.py menjalankan 70/70 uji tanpa melewati kasus, memulihkan penanda 101 dan 202 serta menghasilkan dua AX complete.

Pada b7510f5, dengan kode inti identik dan sebelum penambahan uji terakhir, verify_dependencies.py, verify.py, control.py, journal.py, reservations.py, source.py, executor.py, p2.py, staging.py, local_copy.py dan gcs.py lulus. Staging melanjutkan unggah dari 8.388.608 dengan satu GET. Jurnal memulihkan posisi 72/100 dan mempertahankan sumber. Lihat [catatan pengembangan](development-report.md) untuk kegagalan awal beserta perbaikannya.

Pengujian relay menggunakan dua adapter byte sintetis di memori. Kualifikasi layanan nyata dan aktivasi produk tidak tercakup.

## Tester independen

Sol 6.2 medium memeriksa 527ec80. Kedua perintah keluar 0.

* python3 tools/check.py meluluskan BTE 64/64 termasuk sebelas uji relay, BDSM, BTFS dan workspace. Lint bersih.
* python3 -Bu tests/macos/workspace.py meluluskan dua salinan HEAD bersih. Masing-masing menjalankan 64/64 uji BTE. Kedua host tetap dapat dibangun saat saudara rusak. Inti mandiri lulus 64/64. Ketiga kesalahan sintaks sintetis ditolak sesuai harapan.
