# 020 · Tes integrasi pada c0a5f0c

Kode ece6da9 tidak berubah sesudah review. Tester Sol medium memeriksa 23 berkas terhadap f5655c2, indeks, berkas baru dan git diff --check. Leader menjalankan pengujian runtime pada macOS arm64 dengan fixture sintetis privat. Semua perintah berikut keluar 0.

| Perintah atau runner | Hasil pada sumber gabungan |
|---|---|
| python3 tools/check.py dan BLOOD_NO_VERDICT_CACHE=1 blood test | Empat target, 47 tes inti dan 53/53 tes workspace |
| python3 -B tests/macos/workspace.py | Dua klon bersih. Tiga kegagalan sintaks sengaja terdeteksi. Host saudara dan inti tetap mandiri |
| python3 tests/macos/gcs.py --large | Lulus sebelum dan sesudah review. AC-1 daftar berhalaman, UTF8, CRC dan baca bersyarat. AC-2 dua syarat PATCH, slot kosong dan tiga balapan. AC-3 posisi parsial, SIGKILL pada 4 GiB dan sisa 9 byte, satu PUT untuk pemulihan kosong. AC-4 adopsi tunggal dan isolasi. AC-5 izin, veto, kunci dan sesi privat |
| BLOOD_NO_VERDICT_CACHE=1 python3 -Bu tests/macos/verify.py | 53/53 dijalankan, 90 referensi probe, SQLite pulih pada 101 dan 202, jurnal 72/100 dan dua AX complete |

Regresi lain memakai python3 -Bu di tests/macos, dependensi privat 015 untuk server, WsgiDAV dan libcurl, MinIO lokal dari .blood/038/minio dan lingkungan Python privat 038 untuk matrix.py.

* source.py dan source_network.py memulihkan keputusan 023 setelah 9/13 bagian dari 100 MiB dengan satu kiriman SFTP dan satu versi S3. control.py, reservations.py, journal.py dan verify_dependencies.py memeriksa veto, reservasi, jurnal 72/100 dan tiga uji dependensi.
* PYTHONPATH=. .blood/038/venv/bin/python -Bu tests/macos/p1/matrix.py meluluskan 7/7 kasus 038 termasuk Azurite. servers/loopback.py memeriksa FTP, FTPS, SFTP dan pembatalan termasuk koneksi diam.
* volumes.py, volume_operator.py dan volume_network.py memeriksa citra APFS dan WebDAV privat. Saat koneksi putus kedua arah berhenti pada 1 MiB. Setelah identitas berubah, operasi ditahan tanpa mutasi. Dua pelepasan volume berhasil.
* BTE_LARGE=1 local_copy.py membandingkan 4.294.967.299 byte dengan RSS 12.926.976. S3_LARGE=1 s3.py memverifikasi 4.294.967.297 byte, 513 bagian unik, satu finalisasi dan SHA256 cocok.

[Prasyarat, cara uji dan batas per AC](../020-bte-transfer-gcs.md#pengembangan-lokal-dan-kualifikasi-akhir) serta [prosedur operator](development-report.md#kualifikasi-akhir-yang-belum-dijalankan) tetap berlaku. Bukti layanan resmi belum tersedia. Angka pada arsip di bawah hanya untuk basis lama.

---

## Arsip 020 · Pengujian lokal pada 5f6d6e3

**Lulus lokal, kualifikasi GCS tertunda.** Kode 06cac7c tidak berubah saat pencatatan review. Tester Sol medium yang dikonfirmasi metadata host memeriksa diff dari 0dc2b69, indeks dan berkas baru. Direktori kerja bersih, git diff --check keluar 0. Pengujian memakai macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6, Swift 6.4.4, Apple Clang 21 dan data sintetis privat.

| Pelaksana dan perintah | Keluar | Pengamatan |
|---|---|---|
| Tester, python3 tools/check.py | 0 | Empat target, 42 tes inti |
| Tester, BLOOD_NO_VERDICT_CACHE=1 blood test | 0 | 48 dijalankan dan lulus |
| Tester, python3 -B tests/macos/verify_dependencies.py | 0 | Tiga kasus negatif dependensi |
| Tester, python3 -B tests/macos/workspace.py | 0 | Dua klon bersih, kegagalan sintaks sengaja terdeteksi dan host saudara tetap terpisah |
| Leader, python3 tests/macos/gcs.py --large | 0 | Server HTTP di 127.0.0.1 dengan proses probe, transport sistem dan Blood. Build kualifikasi juga dikompilasi dan menolak loopback |
| Leader, BLOOD_NO_VERDICT_CACHE=1 python3 -B tests/macos/verify.py | 0 | Pada kode 06cac7c, 48 tes, 83 referensi probe, restart 101 dan 202, jurnal 72/100, dua AX complete. Tester memeriksa ulang log |
| Leader, BTE_LARGE=1 python3 -B tests/macos/local_copy.py dan python3 -B tests/macos/control.py | 0 | 4.294.967.299 byte sama, RSS 12.238.848, jadwal dan veto bertahan setelah proses mati |
| Leader, S3_LARGE=1 MINIO_BIN="$PWD/.blood/020/minio" python3 -B tests/macos/s3.py | 0 | MinIO lokal, 4.294.967.297 byte, 513 bagian unik dan satu finalisasi dengan SHA256 cocok |

## Kriteria dan batas

| AC | Bukti akhir lokal | Kualifikasi yang belum dijalankan |
|---|---|---|
| AC-1 | Halaman bertoken, nama UTF8 yang tampak sama, publikasi eksklusif dan pembacaan bersyarat. CRC salah, redirect dan perubahan generasi tidak menghasilkan berkas akhir | Daftar beberapa halaman dan unduh sampel dari prefiks uji resmi. Bandingkan ukuran, isi, CRC dan generasi dengan inventaris independen |
| AC-2 | Dua kondisi PATCH, nama terisi dan tiga balapan menahan mutasi. Pengulangan konflik tidak mengirim ulang | Gunakan dua penulis resmi dan riwayat versi. Periksa 412 termasuk balapan saat sesi sudah aktif sampai publikasi |
| AC-3 | Setelah putus pada 1.789 byte, kirim mulai byte 1.789. SIGKILL pada 4 GiB menyisakan 9 byte. BUG-002 teratasi dengan satu sesi, satu PUT dan satu versi sesudah dua pemulihan berkas kosong. Range mustahil dan 308 saat mengirim kosong ditahan | Putus proses pada sesi resmi, ukur posisi persisten dan rentang pertama sesudah restart. Verifikasi CRC akhir |
| AC-4 | Kehilangan balasan akhir diikuti dua pemulihan menghasilkan satu versi dan satu bukti lokal. UUID asing menahan adopsi, ukuran atau CRC salah mengisolasi hasil | Putus balasan akhir di bucket berversi dan cocokkan satu versi serta UUID setelah pemulihan berulang |
| AC-5 | Jeda dan veto lintas proses, kunci penulis, izin dan profil, lokasi sesi, mode privat dan penolakan origin lintas build | Uji pencabutan izin, kedaluwarsa dan pembaruan token resmi dengan pemeriksaan identitas dan diagnostik |

Gunakan hanya akun sintetis terisolasi, bucket uji berversi, prefiks unik, izin minimum sesuai [scope](../020-bte-transfer-gcs.md) dan persetujuan biaya terpisah. [Instruksi build, grant dan penggunaan](development-report.md#kualifikasi-akhir-yang-belum-dijalankan). Server lokal memodelkan respons. Ia tidak membuktikan semantik layanan. Tidak ada rilis atau aktivasi produk.
