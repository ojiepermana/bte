# Pengujian akhir 001 · PASS

Tester Sol pada main 3c72d383e63df1fc8076f8bb41cdba54609b8a9b. Kode sama dengan e73bbc0. macOS 27.3.1 arm64, Blood 0.0.23 d1b78d0b store ce5d0f30, Apple Clang 21.0.0, Swift 6.4.4, SQLite 3.54.0 dan Python 3.9.6.

* `BLOOD_NO_VERDICT_CACHE=1 python3 tests/macos/verify.py` keluar 0. Check dan lint bersih. Dua uji dijalankan, dua lulus, nol gagal, dilewati atau ditolak. Tiga build berhasil.
* `clang -Wall -Wextra -Werror -fsyntax-only apps/probe/read.c shared/desktop/note.c` keluar 0.

| Kriteria | Hasil yang diperiksa | Pengamatan |
|---|---|---|
| AC-1 | Jendela terlihat per proses | WindowServer melihat BDSM 12885 dan 12903, BTFS 12889 dan 12906. Runner menghentikan proses sesudah observasi. |
| AC-2 | Baca kembali penanda terpisah | Keluaran awal 0, isi awal 11 dan 22. Restart 101 dan 202. Kedua host keluar 1 untuk 101.5 dan file rusak. Nilai dan file tetap utuh. |
| AC-3 | Berjalan sebelum desktop | Peta hanya probe ke bte, skipped=0. otool hanya libSystem.B.dylib. Eksekusi normal keluar 0. |
| AC-4 | Offset 4294967313 | Batas file 1024 byte memicu keluar 1, status −1 tanpa baca atau callback. ABCD menghasilkan 2 baca dan 2 callback, status 0. Batal setelah AB menghasilkan 1 baca dan 1 callback, status 1. Tidak ada pointer callback yang disimpan. |
| AC-5 | Inspeksi sumber dan risiko | Manifest dan kunci paket tanpa TLS atau kriptografi Blood. Batas memori, pemeriksaan host, lisensi dan paket tercatat di panduan uji. |
