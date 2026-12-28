# Verifikasi pengembangan 001

Astra menulis kode dan uji di sesi utama. Basis desain c95bb63, implementasi 1b702be dan suite 94c8a8b di main. Lingkungan macOS 27.3.1 arm64, Clang 21.0.0, Blood 0.0.23 d1b78d0b, SQLite 3.54.0.

| Kriteria | Pengamatan sesi utama | Hasil |
|---|---|---|
| AC-1 | Build terpisah. WindowServer melihat BDSM PID 4950 dan 4965 serta BTFS 4960 dan 4967, ukuran 354 × 158 atau 360 × 160. | Lulus |
| AC-2 | Nilai awal 11 dan 22. Setelah penggantian eksternal, keluaran proses baru previous=101 dan previous=202. SELECT akhir cocok. Kedua berkas rusak tetap utuh, keluar 1 sesuai harapan. | Lulus |
| AC-3 | Peta probe ke bte, otool hanya libSystem. Proses keluar 0 sebelum desktop dimulai. | Lulus |
| AC-4 | Offset 4294967313, selesai 2 baca dan 2 callback, batal 1 dan 1. Inspeksi C menunjukkan panggilan langsung tanpa retensi. | Lulus |
| AC-5 | [Risiko](../../../tests/macos/README.md) dan pemeriksaan manifest, kunci paket serta sumber. Tidak ada impor jaringan, TLS atau kriptografi pada jalur uji. | Lulus |

`python3 tests/macos/verify.py` keluar 0, termasuk blood check, lint tanpa temuan, test 2/2 dan ketiga build. `clang -Wall -Wextra -Werror -fsyntax-only apps/probe/read.c shared/desktop/note.c` keluar 0. Saat menyusun kode, pemeriksaan awal menolak modul desktop yang belum lengkap, argumen teks dan penempatan layanan. Signatur dan pemberian layanan di main diperbaiki. Peringatan penanganan galat umum diselesaikan dengan IoError spesifik.

Subagent Developer Sol memeriksa 94c8a8b tanpa perubahan. Runner keluar 0, PID 5478 dan 5486 untuk BDSM, 5482 dan 5488 untuk BTFS. Nilai 101 dan 202 serta kedua jalur callback cocok. BLOOD_NO_VERDICT_CACHE=1 blood test lulus 2/2.

## Integrasi ulang

[BUG-001](bugs/BUG-001.md) diperbaiki di 830b089. Developer Sol kedua menguji tanpa cache, keluar 0, PID restart 7250 dan 7252. Setelah perubahan eksternal f74bcd5, Developer Sol ketiga membandingkan 49998cc terhadap 830b089. Sumber, manifest dan suite identik. Runner keluar 0, dua tes dari cache, jendela 360 × 160, restart 101 dan 202. Probe menghasilkan 0/0/−1, 2/2/0 dan 1/1/1 untuk jumlah baca, callback dan status.

Pada 101c48b setelah commit README eksternal, pemeriksa Sol keempat memastikan git diff --exit-code 830b089..101c48b pada seluruh masukan build dan suite keluar 0. Runner juga keluar 0, dua tes dari cache, jendela 354 × 158 dan 360 × 160, nilai lama 101 dan 202 serta penolakan pecahan dan file rusak sesuai harapan.
