# 018 · Integrasi lokal, 2 Januari 2027

Basis main 820abca. [Handoff](resume-report.md) dan [kualifikasi per AC](../018-bte-multipart-dan-rekonsiliasi.md#pengembangan-lokal-dan-kualifikasi-akhir). Rancangan dan implementasi arsip dipertahankan. Build Swift biasa dibatasi ke MinIO loopback. Hanya runner --sandbox yang mengaktifkan S3_QUALIFICATION. Tidak ada integrasi produksi.

* Leader Astra menjalankan S3_LARGE=1 dengan MINIO_BIN lokal dan python3 tests/macos/s3.py, keluar 0. AC-1 daftar dan baca 65.537 byte, konflik lokal dan penolakan akses. AC-2, 513 bagian unik untuk 4.294.967.297 byte, dua SIGKILL dan pemeriksaan lima halaman pada fixture kecil. AC-3, SHA256 penuh cocok, byte rusak diisolasi, HTTP 412 menjaga objek pesaing. AC-4, balasan putus, Error dalam 200 dan XML terpotong, satu versi dan satu finalisasi. AC-5, sesi pengganti, veto, izin dan pengakuan bagian dengan checksum. Ketiga regresi BUG-001 hingga BUG-003 lulus.
* Developer integration018 (metadata host gpt-6.3-astra high) memeriksa checkout yang sama. python3 tools/check.py keluar 0 untuk empat target, 38/38 dan lint bersih. python3 tests/macos/verify.py keluar 0, 44/44, 80 referensi probe, restart privat serta AX kedua host. python3 tests/macos/control.py dan python3 tests/macos/local_copy.py termasuk BTE_LARGE=1 keluar 0. Salinan besar 4.294.967.299 byte.
* Pengembangan, review dan tes lokal memiliki gate tersendiri. AWS dan R2 belum diuji. Bagian berikut merekam keadaan arsip sebelum perubahan arahan pengguna.

## Arsip verifikasi pengembangan

Pada 28 Desember 2026 di macOS 27.3.1 arm64, Blood 0.0.23, cabang main, kode terakhir a9ce250507fca25664a58b3b51630adf39263e5a. Dua fitur masih in-progress, 0/2 selesai. Centang anak /develop menunjukkan pekerjaan implementasi lokal. Langkah terakhir [rancangan 0007](../../specs/bte/0007-multipart-s3.md) memerlukan pengujian AWS dan R2. Gate DEVELOP tetap BLOCKED. Belum ada review formal, tahap Tester, persetujuan rilis, PR atau push.

## Pengamatan

| Kriteria | Pemeriksaan | Hasil |
|---|---|---|
| AC-1 | MinIO lokal nyata RELEASE.2025-10-15T17-29-55Z, proses baru pada loopback dan bucket sintetis berversi | Daftar dan baca 65.537 byte cocok. Izin ditolak dan tujuan lokal terisi tidak memublikasikan berkas. AWS dan R2 belum diuji |
| AC-2 | SIGKILL setelah dua bagian dan setelah balasan, sebelum diproses | Tiga bagian, lima halaman, satu finalisasi dan satu versi. Kasus besar 4.294.967.297 byte, 513 nomor masing masing sekali, satu finalisasi dan SHA256 cocok. AWS belum diuji |
| AC-3 | Penulis pesaing tepat sebelum finalisasi, byte berubah saat baca balik, izin biaya, checksum per bagian | HTTP 412 menjaga isi pesaing. Perbedaan satu byte menghasilkan isolated. Tanpa izin hasil normal unverified. Setelah izin diberikan, versi yang sama verified. AWS belum diuji |
| AC-4 | Perantara lokal membuang respons setelah MinIO menjawab 200, mengganti isi dengan Error atau memotong XML | Ketiganya menahan niat. Pemulihan tanpa izin ditahan. Dua pemulihan berizin menghasilkan satu pemanggilan Complete dan satu versi per kasus tanpa penanda hapus. AWS belum diuji |
| AC-5 | Niat tanpa hasil, pembatalan, perubahan sumber dan profil, sesi diaborsi di fixture | Niat ambigu tidak diulang. Sesi yang terbukti hilang sebelum finalisasi mengirim ulang bagian pertama. Keputusan rename dan hapus diuji di inti. Tidak ada hapus sumber |

## Perintah dan cakupan

* Pada a9ce250, `S3_LARGE=1 MINIO_BIN=/path/to/minio python3 tests/macos/s3.py` keluar 0. Ganti path dengan biner MinIO lokal. Biner uji berasal dari paket Homebrew arm64 yang checksum arsipnya diverifikasi. Tidak ada dependensi Blood baru. Uji memakai direktori sementara privat dan kredensial acak. Kata sandbox pada keluaran MinIO menandai uji jalur runner terhadap MinIO saja.
* Pada 7175470, `python3 tools/check.py` keluar 0 untuk bte (36/36), bdsm, btfs dan workspace tanpa temuan lint. `python3 tests/macos/workspace.py` keluar 0 untuk dua salinan HEAD termasuk kegagalan sintaks disengaja. `python3 tests/macos/verify.py` keluar 0 dengan penyesuaian hitungan referensi yang disimpan di a9ce250. Ada 40/40 tes Blood, restart aplikasi, pemulihan jurnal dan AX complete kedua host. Perubahan berikutnya pada adapter Swift dan runner MinIO berada di luar masukan build Blood tersebut.
* [BUG-001](bugs/BUG-001.md), [BUG-002](bugs/BUG-002.md) dan [BUG-003](bugs/BUG-003.md) sudah diperiksa ulang. Verifikasi pengembangan oleh subagent developer018 menemukan dua temuan terakhir. Uji ulang Leader mencakup kedua perbaikan.

## Melanjutkan

Sediakan profil sintetis di luar repo, satu untuk tiap layanan. Jangan gunakan profil pribadi atau produksi. Runner menerima lokasi berkas JSON melalui S3_TEST_PROFILE, akses sementara melalui S3_TEST_ACCESS dan S3_TEST_SECRET, serta S3_TEST_TOKEN untuk AWS. Tidak ada pembacaan profil AWS bawaan. Berkas memuat purpose bernilai isolated-synthetic-018, provider bernilai aws atau r2, account, bucket, region untuk AWS, prefix berbentuk `scope018/<32 digit heksadesimal kecil>/` dan sampleSHA256 berupa 64 digit heksadesimal kecil. Siapkan objek sintetis kecil bernama sample pada prefiks itu.

* `python3 tests/macos/s3.py --sandbox r2` memerlukan daftar dan baca.
* `python3 tests/macos/s3.py --sandbox aws` memerlukan bucket uji berversi, daftar termasuk versi, baca, multipart bersyarat serta persetujuan biaya unggah dan baca balik 4 GiB ditambah satu byte. Gunakan retensi otomatis di sandbox untuk artefak uji. Runner membuat key acak dan tidak menghapus hasil. SIGKILL membuang balasan sebelum pemrosesan. Uji perantara HTTP dan balapan 412 yang dicatat di atas hanya berjalan di MinIO.

Kedua jalur eksternal belum dieksekusi. Lingkungan ini tidak menyediakan konfigurasi tersebut. Setelah bukti tersedia, cocokkan ulang revisi, lintasi gate pengembangan, review model independen dan pengujian akhir sebelum publikasi. Host harus mengonfirmasi model reviewer sesuai workflow. Bila perlu mundur, hentikan pemanggilan adapter dan pertahankan jurnal beserta sesi yang belum pasti.

## Riwayat lokal

Leader Astra menulis spesifikasi, implementasi dan tes secara inline. Peran inspeksi dan validasi menggunakan subagent. Permintaan rute developer018 adalah gpt-6.3-astra high. Debugger meminta gpt-6.2-sol high. Tanda terima model efektif tidak tersedia. Perubahan sumber melibatkan Leader dan Debugger, sehingga independensi peninjau harus diperiksa terhadap keduanya.

| Commit | Perubahan |
|---|---|
| c948e17 | Keputusan 0007 dan progres 018 |
| 094a10c | Transport libcurl, daftar dan unduh, BUG-001 |
| e7373e5 | Kebijakan Blood, probe dan tes inti |
| 7175470 | Jurnal multipart, rekonsiliasi dan runner MinIO |
| 1d8e4d0 | Konsistensi bukti terminal, BUG-002 |
| 57a4a65 | Pemulihan pengakuan bagian, BUG-003 |
| a9ce250 | Hitungan referensi probe yang diperiksa verify.py |

## Perbaikan review lokal

Terra high meminta perubahan pada a1d5482. [BUG-004](bugs/BUG-004.md) menahan bagian berpengakuan yang menghilang dari halaman berikutnya. [BUG-005](bugs/BUG-005.md) mengikat waktu observasi kemampuan endpoint ke jurnal. Profil sandbox juga wajib menyediakan observed dan expires sebagai detik Unix bulat yang masih berlaku. Kedua perbaikan oleh Sol high lulus pengulangan MinIO privat oleh Leader. Tidak ada PUT atau finalisasi untuk inventaris yang kehilangan pengakuan. Tidak ada permintaan dengan profil masa depan atau kedaluwarsa walau kredensial masih berlaku.

Regresi tambahan lokal di basis integrasi keluar 0 untuk verify_dependencies, reservations, volumes, volume_operator, volume_network dengan WebDAV loopback, worker, file_worker, connections, inventory, panels, download, segments, queue024 dan site melalui python3 tests/macos/<nama>.py. Percobaan volumes pertama saat WebDAV aktif melewati 45 detik. Pengulangan terpisah lulus tanpa mengubah timeout atau kode. Citra APFS dan WebDAV sintetis tidak membuktikan perangkat eksternal.
