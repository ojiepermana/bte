# 014 · Hasil pengujian akhir

Tester Sol 6.2 medium menjalankan revisi e4d34d38240131f27b8bc62b47f8e12948d716ae pada macOS 27.3.1 arm64 dengan Blood 0.0.23 dan Python 3.9.6. Perubahan sejak b487645 hanya menyentuh status dan laporan review. Semua percobaan SQLite menggunakan direktori sementara privat.

| Perintah | Hasil yang diharapkan dan diamati | Keluar |
|---|---|---|
| `python3 tools/check.py` | BTE 33/33, lint bersih, build BDSM, BTFS dan workspace lulus | 0 |
| `python3 tests/macos/connections.py` | AC-1 sampai AC-5 lulus. Status bertanggal bertahan, daftar ditolak saat sampel tetap terbaca, AppKit menguji subfolder. Dua sisa ditemukan setelah restart. Putus akun menahan penerbitan. Akar baca saja dan antrean tanpa izin ditahan. Produksi menolak seret tanpa isian dan menerima salinan yang sesuai. | 0 |
| `python3 tests/macos/panels.py` | AppKit, pemulihan tab, integritas 3.072.256 byte, perubahan izin, migrasi v2 ke v4 dan interupsi sebelum penerbitan sesuai harapan | 0 |
| `python3 tests/macos/file_worker.py` | Akun, jeda, dua jendela, latar, restart dan migrasi sesudah penghentian paksa lulus | 0 |
| `python3 tests/macos/workspace.py` | Dua klon HEAD tetap bersih. Tiga kesalahan sintaks yang disengaja terdeteksi | 0 |

## Pemeriksaan tambahan AC-4

Leader menjalankan `python3 -B legacy.py` dari skrip sementara, keluar 0. Untuk mengulangi, gunakan fixture legacy di connections.py dengan kedua endpoint dan lingkungan local. Sumber read memiliki kemampuan 1, tujuan write memiliki 3. Dalam satu batch yang masih sah, siapkan copy paused, delete queued dan overwrite paused. Jalankan worker lalu minta resume untuk copy dan overwrite. Hasil `SELECT operation,state,reason FROM transfers ORDER BY id` adalah copy queued tanpa alasan, delete waiting approval dan overwrite paused tanpa alasan. Worker menjawab approval-required untuk timpa. Ini memisahkan larangan hapus dari larangan produksi yang dicatat reviewer. Skenario tambahan bersifat manual.

## Batas bukti

Tidak ada kriteria lokal yang dilewati. Keychain dan UID rekan memakai simulasi. Hasil TF03 dan TF04 berlaku untuk alur lokal dan penolakan jenis koneksi yang belum tersedia. Belum ada sesi jaringan atau verifikasi host key langsung. Bukti TF14 dan TF17 terbatas pada versi, akun dan privasi. Kualifikasi produk penuh mengikuti scope lanjutan.
