# Verifikasi 004

Astra menulis [implementasi](../../../packages/bte/journal.blood), probe dan tes di main. Architect memeriksa rancangan dan meminta pemisahan hak eksekusi dari replay, bukti asli per rentang, pagar ganda, batas retry dan aturan publikasi. Semuanya tercatat dalam [0002](../../specs/bte/0002-jurnal-pekerjaan.md).

Pada 10e9ebd, `python3 tools/check.py` dan `BLOOD_NO_VERDICT_CACHE=1 python3 tests/macos/verify.py` keluar 0. Empat target lulus. Blood menjalankan 18 tes tanpa cache, lint bersih. Probe hanya tertaut libSystem dan memakai 42 simbol BTE. Empat jendela tampil. Kedua host membaca kembali 101 dan 202.

| Kontrak | Bukti teramati |
|---|---|
| AC-1 | [SQLite](../../../tests/macos/journal.py) membatalkan penerimaan parsial, menolak ID berbeda muatan, pemilik usang dan penulisan setelah rollback migrasi. Satu sukses tetap tersimpan meski riwayat tersembunyi. |
| AC-2 | SIGKILL sebelum fsync, setelah fsync dalam transaksi dan setelah commit menghasilkan 0, 0 dan 72 byte. Niat 82 pulih bersama revisi 9, target sementara 11 dan sesi 21. [Tes Blood](../../../packages/bte/journal_tests.blood) memeriksa ambang terpisah serta maksimum u64. |
| AC-3 | Replay memulihkan urutan 4 dan 72 byte. Tes memeriksa rentang beririsan, urutan ganda, celah, laju, waktu dan total kosong. |
| AC-4 | Restart menahan jaringan sampai waktu 10. Tes membedakan permintaan akses, isolasi, rekonsiliasi dan batas lima retry. |

Developer mereproduksi [BUG-001](bugs/BUG-001.md). Setelah perbaikan, jalur utama membaca input jurnal dan probe standar tetap berjalan. Tidak ada perubahan skema produk atau dependensi.

Developer Sol medium mengulang `python3 tools/check.py bte`, `python3 tests/macos/journal.py` dan input BUG-001 pada 10e9ebd. Ketiganya keluar 0 dengan 18 tes lulus dan urutan byte yang sama.
