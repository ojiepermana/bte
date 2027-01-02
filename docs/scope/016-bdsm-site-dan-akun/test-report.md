# 016 · Hasil uji Site dan akun

**Lulus untuk pengembangan lokal.** Kedua fitur tetap menunggu kualifikasi resmi (0/2). Akses layanan pada build biasa tetap terkunci.

Tester independen menguji `main` pada `0953b11d7f002fe35d8db43655f9b978c79962b9`. Perbandingan dengan `9a62e8138b6756a6502f88faa8265d8e4664277e` mencakup 35 berkas, termasuk 16 berkas host serta 7 berkas uji. Hanya laporan review berubah sejak persetujuan `26f5298`. Sebelum pengujian, inventaris perubahan lokal dan berkas tak terlacak kosong. `git diff --check` lulus.

Lingkungan grafis macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6, Apple Clang 21.0.0, Swift 6.4.4 dan SQLite 3.54.0. Worker dan jendela asli berjalan dalam profil privat sementara. Server Site hanya menerima loopback. Dua akun, respons OAuth, browser dan penyimpanan kredensial disimulasikan. Uji callback memakai listener lokal asli. Uji 100 GB berjalan bersamaan dengan rangkaian serial.

## Bukti per kriteria

| Kriteria [0005](../../specs/bdsm/0005-site-dropbox.md) | Harapan | Hasil lokal |
|---|---|---|
| AC-1 | Pisahkan dua akun dalam satu domain dan batasi pemilihan ke akun serta halaman aktif. | Panel native menampilkan domain, dua akun dan 12 entri. PKCE cocok. Callback menerima state sah dan menolak state salah, ganda atau ditolak. Pilihan satu file menghasilkan 5.376.000 byte yang sama persis. Pemilihan jamak, folder menurut ID dan halaman lanjutan berhasil. Pilihan lama serta lintas akun ditolak. Build biasa menolak kunci sintetis dan host resmi. |
| AC-2 | Pulihkan sepuluh tugas dengan satu login dan pemeriksaan per file. Putus menjaga data dan hanya mencabut akses akun yang dipilih. | Setelah restart, satu login memeriksa sepuluh ID. Sembilan file selesai dan satu revisi berubah tertahan. Pencabutan hanya untuk A, akun B tetap aktif. Akun pengganti ditolak. Refresh 503 mempertahankan akses, invalid_grant membersihkan A dan login ulang memulihkan A. Putus aktif mempertahankan 1.048.576 byte dan meminta login. Simpan generik ditolak. Penanda rahasia sintetis tidak muncul pada pratinjau dan berkas SQLite yang diperiksa. |
| AC-3 | Sesudah restart, ambil tepat 22 GB dari 100 GB dan terbitkan setelah pemeriksaan hash. | Worker melanjutkan dari 78.000.000.000 byte. Sebanyak 20.981 rentang yang diperiksa menurut offset mencakup tepat 22.000.000.000 byte tanpa duplikasi atau celah. Status akhir done, ukuran terbit 100.000.000.000 byte dan content_hash cocok. |
| AC-4 | Tahan perubahan identitas, izin atau rentang salah, lindungi parsial dan lanjutkan hanya setelah bukti cocok. | Revisi berbeda pada 78 GB menghasilkan nol permintaan isi dan panjang tetap. Kasus antrean BUG-005 untuk login serta resume juga menghasilkan nol rentang bagi revisi berbeda. HTTP 403, 429 dan 503 mempertahankan 1 MiB tanpa membaca isi. Respons 200 ditahan. Respons 206 dengan kesalahan rentang, total, encoding atau metadata mempertahankan byte dan catatan segmen. Respons benar melanjutkan tepat dari 1 MiB. Isi rusak dan hash kosong salah ditahan, file kosong yang sah terbit tanpa permintaan isi. |

Untuk AC-4, saya menjalankan `python3 -Bu -` (keluar 0) dengan server dan profil dari `tests/macos/site.py` melalui `runpy.run_path`. Di memori, ubah hanya respons get_metadata untuk pilihan pertama setiap kali sesudah daftar baru. Ganti satu atribut per percobaan berupa ID lain, ukuran bertambah satu byte, content_hash 64 nol, revisi lain atau is_downloadable bernilai false. Kelimanya menghasilkan changed, nol pekerjaan tersimpan dan nol permintaan isi. Setelah metadata dipulihkan, byte terbit identik dengan masukan.

Untuk AC-3, fixture mempersiapkan prefiks sparse beserta bukti segmen dan melakukan fsync pada berkas parsial. Hanya 22 GB terakhir melewati jaringan lokal. Worker membaca ulang isi sebelum publikasi. Perintah tambahan `python3 -Bu -` (keluar 0) menghitung referensi independen untuk 100 miliar byte nol menggunakan hashlib per blok 4 MiB termasuk sisa terakhir. Nilai content_hash merupakan SHA256 gabungan digest biner tiap blok dan cocok dengan log uji besar. SHA256 seluruh isi di bawah merupakan referensi masukan sintetis yang dihitung terpisah.

- content_hash `9ed4c1d99258631e08d21d16338b5c1f6fc68ce88b5cf580fcc949805988eaa8`
- SHA256 `20a02d68ac090c90dd03eb5ecf471e7200704e9fc982dbc86475188364b89f07`

## Perintah dan regresi

Setiap perintah dijalankan dari root dengan `python3 -Bu` diikuti argumen berikut. Semua perintah keluar 0. Tiga kegagalan yang disengaja dalam workspace.py dan penolakan basis rusak dalam verify.py sesuai harapan. Tidak ada kegagalan di luar skenario itu.

| Argumen | Hasil yang diperiksa |
|---|---|
| `tests/macos/site.py --100gb` | Pemulihan dan publikasi AC-3 serta penolakan revisi AC-4. |
| `tools/check.py` | Empat target lulus. 35 tes inti lulus, nol gagal, dilewati atau ditolak. |
| `tests/macos/site.py` | AC-1, AC-2 dan AC-4. Migrasi terinterupsi v4 ke v5 mempertahankan kebijakan antrean. |
| `tests/macos/worker.py` | Migrasi, akses terisolasi, WAL, pemulihan, jendela dan restart. |
| `tests/macos/download.py` | Transfer lokal, kegagalan validasi dan pengulangan publikasi setelah restart. |
| `tests/macos/segments.py` | 4.294.967.313 byte dalam 4.097 rentang, batas koneksi, konflik dan interupsi. |
| `tests/macos/queue024.py` | Migrasi, prioritas, kuota, jeda, lima percobaan ulang dan penahanan saat login. |
| `tests/macos/workspace.py` | Dua klon bersih lulus. Tiga kesalahan sintaks yang sengaja disisipkan ditolak sesuai harapan. Paket saudara tetap dapat diperiksa. |
| `tests/macos/inventory.py` | Inventaris, navigasi, revisi dan operasi berkas. |
| `tests/macos/reservations.py` | Reservasi, konflik nama, pemulihan dan publikasi atomik. |
| `tests/macos/control.py` | Kendali, jadwal luring, konflik publikasi dan pemulihan setelah penghentian paksa. |
| `tests/macos/verify_dependencies.py` | Tiga uji kontrak dependensi lulus. |
| `tests/macos/verify.py` | Host, SQLite dan lint lulus. journal.py melanjutkan satu tujuan dari 72/100. desktop.py menyelesaikan uji aksesibilitas kedua host hingga 100.000 pekerjaan. |

## Batas kualifikasi

Ikuti [prasyarat dan cara uji per AC](../016-bdsm-site-dan-akun.md#gate-pengembangan-lokal) pada build kualifikasi terisolasi. Semua hasil layanan berikut masih tertunda.

- AC-1 memerlukan aplikasi baca yang disetujui, browser sistem dan dua akun Dropbox uji untuk membuktikan otorisasi serta pilihan file asli.
- AC-2 memerlukan Keychain dan profil OS uji, kedaluwarsa izin sepuluh tugas, pencabutan resmi, restart serta pemeriksaan log dan ekspor.
- AC-3 memerlukan objek resmi 100 GB dalam kuota uji tanpa biaya. Ukur 78 GB awal yang sungguh diunduh, sisa sesudah restart dan hash layanan.
- AC-4 memerlukan perubahan revisi resmi dengan nama dan ukuran tetap. Periksa nol permintaan isi, keutuhan parsial dan pilihan versi terpisah. AT04 lengkap menunggu 028 dan AT06 lengkap menunggu 019.
