# Penerimaan 004

Tester Sol medium menguji main `49909727aef34cb7eb74a74e7df7dad6f0dc45e5` di macOS 27.3.1 arm64 dengan Blood 0.0.23, Python 3.9.6, Clang 21.0.0, Swift 6.4.4 dan SQLite 3.54.0. Kode identik dengan 7acdd03 yang disetujui reviewer.

| Perintah | Keluar | Hasil |
|---|---|---|
| `python3 tools/check.py` | 0 | Empat target lulus. 19 tes lulus tanpa kegagalan, penolakan atau kasus dilewati. |
| `python3 tests/macos/workspace.py` | 0 | Dua klon bersih lulus. Tiga kesalahan sintaks yang disengaja terdeteksi. |
| `BLOOD_NO_VERDICT_CACHE=1 python3 tests/macos/verify.py` | 0 | Empat jendela muncul. Nilai 101 dan 202 pulih. Probe SQLite privat lulus tiga interupsi. |
| `git diff --check 943ba89...HEAD` dan `git status -sb` | 0 | Tidak ada kesalahan spasi atau perubahan lokal. |

## Kriteria

* AC-1. Transaksi parsial dibatalkan. Replay mengembalikan 42. Versi usang dan pemilik lama ditolak. Kegagalan migrasi membatalkan DDL dan versi serta menahan mutasi. Riwayat tersembunyi tetap menyimpan satu sukses dan keputusan mempertahankan sumber. Hanya tujuan indeks 1 dilanjutkan di 72%.
* AC-2. [SIGKILL](../../../tests/macos/journal.py) sebelum fsync, setelah fsync sebelum commit dan setelah commit memulihkan 0, 0 dan 72 byte unik. Revisi, referensi sementara, sesi, niat dan bukti sesuai. Ambang 2 detik dan 16 MiB diuji terpisah.
* AC-3. [Tes inti](../../../packages/bte/journal_tests.blood) menghitung 72 byte unik saat rentang beririsan. Duplikat diabaikan. Celah meminta snapshot baru. Total kosong atau nol menghasilkan persentase kosong.
* AC-4. Izin meminta akses, integritas meminta isolasi, jaringan tanpa efek menunggu tenggat hingga lima retry. Hasil ambigu meminta rekonsiliasi. Niat terbuka menahan retry. Integritas dengan efek terkonfirmasi meminta isolasi sekaligus rekonsiliasi.

Probe memakai tujuan dan referensi sesi sintetis. Bukti ini tidak menyatakan B02 lulus untuk produk.
