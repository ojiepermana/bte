# 022 · Pengujian kualifikasi lokal

## Integrasi pada 57c294b60d88658541cb467fab90664a7d21fdcd

macOS 27.3.1 arm64, Swift 6.4.4, Blood 0.0.23. Semua data sintetis, SQLite privat dan port loopback dinamis. Prefix dan versi dependensi sama dengan catatan arsip. MinIO memakai biner lokal .blood/053/minio melalui tautan .blood/022/minio/bin/minio. Perintah akhir berikut keluar 0. Regresi Leader dimulai pada sumber gabungan dan berakhir sesudah review tanpa perubahan kode.

| Pelaksana dan perintah | Hasil |
|---|---|
| Tester Sol 6.2 medium, `BLOOD_NO_VERDICT_CACHE=1 python3 tools/check.py` dan `python3 -B tests/macos/workspace.py` | 55/55 tes inti, lint dan empat target lulus. Dua klon HEAD bersih, tiga kesalahan sintaks yang disengaja terdeteksi. |
| Tester, `MINIO_BIN="$PWD/.blood/022/minio/bin/minio" S3_LARGE=1 python3 -Bu tests/macos/locations.py --large --minio` | Empat salinan dalam satu workspace, kedua arah sebelum dan sesudah tukar panel. Arah pulih tanpa transfer otomatis. TF15 menahan benturan prefix dan timpa. Sepuluh fixture cocok dua arah pada 1.048.593 serta 4.294.967.313 byte. GCS menolak generasi basi. SHA256 MinIO cocok untuk 513 bagian dalam satu finalisasi. |
| Leader, `.blood/022/deps/bin/python -B tests/macos/servers/loopback.py --btfs` lalu ulangi dengan `--large` | FTP, FTPS dan SFTP masing-masing 4.295.103.875 byte dua arah, isi cocok dan pembatalan paralel terisolasi. |
| Leader, `export BTFS_VOLUME=1 PATH="$PWD/.blood/022/deps/bin:$PATH"` lalu `python3 -B tests/macos/volumes.py` dan `python3 -B tests/macos/volume_network.py` | APFS privat dan WebDAV lokal. Dua putus sambung, tahan kedua arah pada 1 MiB serta tolak penggantian identitas atau revisi tanpa mutasi. hdiutil memperingatkan bahwa sintaks attach dan detach akan dihapus. |
| Leader, `BLOOD_NO_VERDICT_CACHE=1 python3 -Bu tests/macos/<nama>.py` | verify_dependencies, panels, connections, inventory, file_worker, local_copy, reservations, control, journal dan verify lulus. Inventaris 9.301 entri hingga kedalaman 300. Verify 61/61, pemulihan SQLite 101 dan 202 serta dua AX complete. |
| Leader, runner yang sama dengan `MINIO_BIN="$PWD/.blood/053/minio"` | server_copy, staging, executor, gcs --large dan s3 dengan S3_LARGE=1 lulus. GCS melanjutkan pada 4 GiB dan memeriksa CRC32C penuh. MinIO memverifikasi 4.294.967.297 byte, 513 bagian unik, satu finalisasi dan SHA256. Uji 036 tetap menahan kombinasi CRC32C yang tidak didukung sebelum publikasi. |

Saat pengembangan, `python3 -B tests/macos/locations.py --minio` dengan MINIO_BIN lokal sempat keluar 1 karena build kedua menghilangkan sumber copy. Setelah memakai builder bersama, perintah yang sama keluar 0. Panggilan `build(..., qualification=True)` untuk gcs dan s3 juga berhasil dalam direktori sementara privat tanpa mengakses layanan eksternal.

## Riwayat checkout asal

macOS 27.3.1 arm64, Swift 6.4.4 dan Blood 0.0.23. Semua layanan mendengarkan di loopback dengan port dinamis. Gunakan direktori privat untuk SQLite dan data sintetis. Perintah dijalankan dari root. Prefix privat .blood/022/deps berisi Python 3.12, libcurl 8.24.0, libssh2 1.11.1, pyftpdlib 2.2.0, pyOpenSSL 26.5.1, AsyncSSH 2.25.0, WsgiDAV 4.3.3 dan Cheroot 11.1.2. MinIO lokal memakai RELEASE.2025-10-15T17-29-55Z.

## Verifikasi akhir pada 3e1ce29837c6284481d6e39f65f59358d8f79bc5

**PASS lokal.** Tester Sol 6.2 medium memeriksa 26 berkas dalam diff penuh dari 8e349c5, indeks bersih dan hasil uji berikut. Leader menjalankan regresi tambahan pada revisi yang sama.

| Pelaksana dan perintah | Pengamatan | Exit |
|---|---|---|
| Tester, `BLOOD_NO_VERDICT_CACHE=1 python3 tools/check.py` | 47 dari 47 tes inti, lint, kedua host dan workspace lulus | 0 |
| Tester, `python3 -B tests/macos/workspace.py` | Dua salinan bersih HEAD lulus. Kesalahan sintaks yang sengaja disisipkan terdeteksi | 0 |
| Tester, `MINIO_BIN="$PWD/.blood/022/minio/bin/minio" S3_LARGE=1 python3 -B tests/macos/locations.py --large --minio` | TF02 dan TF06 memeriksa empat salinan pada satu workspace, kedua arah sebelum dan sesudah tukar panel. Isi, arah setelah pemulihan dan larangan transfer otomatis sesuai. Sepuluh fixture cocok dua arah untuk 1.048.593 dan 4.294.967.313 byte. TF15 menolak urutan salah, key keluar prefix dan timpa. GCS loopback menahan generasi basi. MinIO lokal memverifikasi 4.294.967.297 byte, 513 bagian unik dan satu finalisasi | 0 |
| Tester, probe Swift sementara dengan BTFS_QUALIFICATION | Tidak ada keluaran setelah izin tulis dicabut, sesi berubah setelah pertukaran, profil produksi, izin kedaluwarsa, daftar parsial, baca balik tanpa izin atau dua remote langsung | 0 |
| Leader, `.blood/022/deps/bin/python -B tests/macos/servers/loopback.py --btfs` lalu ulangi dengan `--large` | FTP, FTPS dan SFTP dua arah 4.295.103.875 byte per protokol. Isi cocok. Pembatalan, sesi berubah dan batas resume diperiksa. Uji biasa sempat timeout saat unggah FTP dalam pengujian serentak. Pengulangan terpisah dengan batas yang sama meluluskan kedua perintah | 1 awal, 0 dan 0 ulang |
| Leader, `export BTFS_VOLUME=1 PATH="$PWD/.blood/022/deps/bin:$PATH"` lalu `python3 -B tests/macos/volumes.py` dan `python3 -B tests/macos/volume_network.py` | Citra APFS dan WebDAV privat. Dua siklus lepas dan sambung, kedua arah tertahan saat luring, identitas baru tidak menggantikan tujuan lama | 0 |
| Leader, `BLOOD_NO_VERDICT_CACHE=1 python3 -Bu tests/macos/<nama>.py` | verify_dependencies, panels, connections, inventory, file_worker, local_copy, reservations, control, journal dan verify lulus. Inventaris 9.301 entri hingga kedalaman 300. Verify meluluskan 53 tes, restart 101 dan 202 serta dua AX complete | 0 |
| Leader, `python3 -Bu tests/macos/gcs.py --large` | Lima AC loopback. CRC32C penuh cocok setelah restart pada 4 GiB dengan 9 byte tersisa | 0 |

## Bukti pengembangan sebelumnya

| Revisi dan perintah | Hasil | Exit |
|---|---|---|
| Pengembangan 0965a6e, `python3 tools/check.py` | 47 tes inti, lint, kedua host dan workspace lulus | 0 |
| Regresi dimulai pada 0965a6e, `BLOOD_NO_VERDICT_CACHE=1 python3 -Bu tests/macos/<nama>.py` | verify_dependencies, workspace, panels, connections, inventory, file_worker, local_copy, reservations, control, journal dan verify lulus. Dua klon dan kegagalan sintaks sengaja terdeteksi. Inventaris 9.301 entri dan kedalaman 300. Verify menjalankan 53 tes, restart 101 dan 202 serta dua AX complete | 0 |
| Pengembangan dan pengulangan sebelum perbaikan prefix, `S3_LARGE=1 MINIO_BIN="$PWD/.blood/022/minio/bin/minio" python3 -B tests/macos/locations.py --large --minio` | Sepuluh fixture TF06 membandingkan 4.294.967.313 byte tiap arah dengan cmp. MinIO lokal mengunggah 4.294.967.297 byte dalam 513 bagian unik, satu finalisasi dan SHA256 cocok | 0 |
| Sebelum perbaikan prefix, `.blood/022/deps/bin/python -B tests/macos/servers/loopback.py --btfs --large` | FTP, FTPS dan SFTP mengunggah dan mengunduh 4.295.103.875 byte per protokol, isi cocok dan callback pembatalan selesai | 0 |
| fc68030, `MINIO_BIN="$PWD/.blood/022/minio/bin/minio" python3 -B tests/macos/locations.py --minio` | Panel, tab, prefix nonkosong, key Unicode, versi, halaman kosong dan urutan salah, izin, nama bentrok dan mutasi ambigu. Sepuluh fixture dua arah 1.048.593 byte. GCS HTTP menolak generasi basi. MinIO nyata lokal meluluskan daftar tanpa baca, unduh tanpa versi, pemulihan, kehilangan respons dan satu versi | 0 |
| fc68030, `.blood/022/deps/bin/python -B tests/macos/servers/loopback.py --btfs` | Ketiga protokol dua arah, akun dan sesi berubah, sambung ulang, pembatalan dan batas resume | 0 |
| fc68030, `export BTFS_VOLUME=1 PATH="$PWD/.blood/022/deps/bin:$PATH"` lalu `python3 -B tests/macos/volumes.py` dan `python3 -B tests/macos/volume_network.py` | APFS dan WebDAV dua arah. Saat offline, kedua arah tertahan di 1 MiB. Dua siklus lepas dan sambung, identitas berubah tertahan, isi sumber utuh | 0 |

## Batas bukti

Angka sepuluh fixture mengukur transport sintetis yang sama dengan identitas terpisah. Bukti native mengikuti [015](../015-bte-volume-dan-server-file/test-report.md), [018](../018-bte-multipart-dan-rekonsiliasi/test-report.md) dan [020](../020-bte-transfer-gcs/test-report.md). Pengujian ini tidak mengesahkan disk eksternal, NAS fisik, layanan FTP, FTPS dan SFTP nyata, AWS, R2 atau GCS resmi. Jangan menganggap simulasi gangguan sebagai bukti respons hilang di layanan tersebut. Baca balik berbiaya menunggu persetujuan.
