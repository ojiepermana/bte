# Penerimaan 006 pada main

Tester Sol medium menguji `daa4bb18a9d7baa745f8de74e86f521d22131e69` tanpa perubahan kode. Sumber identik dengan f2c69fd yang disetujui. Mac arm64, macOS 27.3.1, Blood 0.0.23, Python 3.9.6, Swift 6.4.4, Clang 21.0.0 dan SQLite 3.54.0. Data SQLite dibuat di direktori sementara privat.

| Perintah | Keluar | Hasil |
|---|---|---|
| `python3 tools/check.py` | 0 | 21/21 tes inti, pemeriksaan, lint dan build seluruh target lulus |
| `python3 tests/macos/reservations.py` | 0 | Keempat kelompok di bawah lulus |
| `python3 tests/macos/workspace.py` | 0 | Dua salinan HEAD lulus, kegagalan sintaks buatan terisolasi |
| `python3 tests/macos/verify.py` | 0 | 25/25 termasuk 22 dari cache, restart, probe, SQLite, jurnal dan AX complete untuk kedua host |
| `python3 tests/macos/journal.py` | 0 | Hanya tujuan 1 dilanjutkan dari 72/100, sumber dipertahankan |

## Hasil yang diperiksa

* AC-1. Hak baca bertahan setelah SIGKILL. Objek, induk dan alias tertahan sampai pelepasan terakhir. Perbandingan menghormati kedua hak baca.
* AC-2. Satu penulis menang. Registrasi gagal tidak meninggalkan hak parsial. Bukti usang, versi asing dan penyimpanan hilang ditolak. Objek lain tetap dapat digunakan.
* AC-3. Kebijakan konflik lulus. Benturan kapitalisasi dan Unicode menghasilkan akhiran (2) yang tetap setelah restart. Pesaing mendapat (3).
* AC-4. Jalur keluar akar, putaran, alias, pohon sumber, perubahan induk atau revisi, perebutan slot dan hilangnya jaminan menghentikan publikasi. Isi salah dengan ukuran sama ditolak sebelum niat. Setelah koreksi inode tetap sama.

Tidak ada kegagalan atau kasus yang dilewati dalam rencana ini. Uji reservasi memakai dua proses contoh, terpisah dari uji restart desktop.
