# 013 · Hasil pengujian akhir

**PASS** pada macOS 27.3.1 arm64 dengan Blood 0.0.23 dan Python 3.9.6. Tester Sol medium menguji c12f71ec0bcf34bc25a9504528a7e8e945e2a723. Sumber terakhir 0553454e1bbbe0f3d21135feb9c5fc7146b93cb3. Profil dan SQLite privat sementara. Tidak ada uji wajib yang gagal atau dilewati.

| Perintah | Durasi | Keluar | Hasil |
|---|---|---|---|
| python3 -B tests/macos/segments.py | 39,04 dtk | 0 | AC-1 sampai AC-4 pada HTTP loopback, worker, disk dan jendela |
| python3 -B tests/macos/download.py | 14,00 dtk | 0 | 200, ukuran tidak diketahui, checksum, respons terpotong, kegagalan tulis, TLS ditolak, dua restart tanpa pengulangan, panel unduhan |
| python3 -B tests/macos/worker.py | 30,01 dtk | 0 | Enam peluncuran memakai satu PID, 400 transisi, SIGKILL, migrasi v3, LaunchAgent terisolasi, UI dan restart |
| python3 tools/check.py | Leader | 0 | 33 uji BTE, lint bersih, build BDSM, BTFS dan probe |
| python3 -B tests/macos/workspace.py | Leader | 0 | Dua klon bersih lulus. Tiga kesalahan sintaks yang sengaja disisipkan di salinan terdeteksi dan target terpisah tetap dapat dibangun |

## Bukti penerimaan

* AC-1. 6.291.473 byte dalam tujuh permintaan dengan puncak dua koneksi. 4.294.967.313 byte dalam 4.097 rentang tepat tanpa tumpang tindih dengan puncak empat koneksi. SHA256 dari file cocok dengan pembanding Python, `598ed4806786fa423bd802d9dee7bc5ae76592536700bcae63b5e5523553f1c1`. Pada 18 pekerjaan, maksimal delapan per host dan 16 global. Probe C menguji jendela dua detik, kenaikan 4% dan 5%, penarikan slot dan batas delapan per file.
* AC-2. Setelah SIGKILL, delapan respons yang salah menjaga parsial tetap identik. Hanya celah 1 MiB diminta lagi. Respons 416 diterima saat validator, total, cakupan dan hash benar. Halaman login tanpa tipe, termasuk komentar dan tag terpecah, ditolak pada 200 dan 206. Data biner pembanding utuh.
* AC-3. Worker memulihkan segmen yang selesai acak. Penggantian folder, izin tulis yang dicabut dan simulasi tidur menghentikan tulis. Perubahan dipulihkan sebelum retry. Dua ribu byte tetap dijeda setelah tidur dan restart. Untuk aliran tunggal uji checkpoint memeriksa 2.000 byte sebelum selesai. Untuk segmen, fsync mendahului tiap commit paling banyak 1 MiB.
* AC-4. Versi lama setelah tindakan ditolak, progres saja tetap mengizinkan jeda. Jeda melepaskan slot. Pembatalan saat GET tertahan berhasil dengan pilihan simpan atau bersihkan walau tujuan hilang. Retry konflik nama menunggu persetujuan lalu menghasilkan satu artefak, satu riwayat dan satu evaluasi tanpa GET tambahan. Panel Kelola menerapkan satu pilihan dan menjelaskan satu yang dilewati melalui AX.

Gangguan disk penuh dan sleep disimulasikan. Perpindahan direktori menggantikan pelepasan volume fisik. Keychain memakai pengganti uji dan UID disimulasikan. Bukti B03 terbatas pada HTTP BDSM. Pengujian akun, browser, jadwal, otomasi dan kandidat rilis berlangsung pada scope masing-masing.
