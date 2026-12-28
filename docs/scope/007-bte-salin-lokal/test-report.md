# Penerimaan 007 · main

Tester Sol medium menguji d1d9b0df12f72a2dd66c7ad4ceb07d515f0fb87d. Selisih terhadap 8137327 yang disetujui hanya laporan review. Leader menjalankan workspace.py pada HEAD yang sama. macOS 27.3.1 arm64, Swift 6.4.4, Python 3.9.6, Blood 0.0.23. Semua basis data uji berada dalam direktori sementara privat.

| Perintah | Keluar | Hasil |
|---|---|---|
| `python3 tools/check.py` | 0 | 23 dari 23 tes inti dijalankan dan lulus. Pemeriksaan, lint dan build host serta workspace lulus |
| `BTE_LARGE=1 python3 tests/macos/local_copy.py` | 0 | AC-1 sampai AC-4 lulus, rincian di bawah |
| `python3 tests/macos/journal.py` | 0 | Tujuan 1 melanjutkan pada 72/100. Sumber tetap ada |
| `python3 tests/macos/reservations.py` | 0 | Empat kelompok hak, pemulihan, konflik dan publikasi lulus |
| `python3 tests/macos/verify.py` | 0 | 27/27 termasuk 26 dari cache. Peta 45 referensi, skipped=0, hanya libSystem. Restart BDSM 101 dan BTFS 202. Kedua host mencapai AX complete |
| `python3 tests/macos/workspace.py` | 0 | Dua salinan bersih lulus empat target. Tiga kesalahan sintaks sengaja disisipkan dan terdeteksi. Host lain tetap lulus |

## Hasil per kriteria

* AC-1. Daftar sumber, berkas kosong dan biner lulus. cmp cocok untuk 4294967299 byte. RSS puncak proses verify 12206080 byte di bawah batas regresi 96 MiB.
* AC-2. SIGKILL sebelum pencatatan memulai ulang pada nol, termasuk sesudah flush. Pemicu ukuran dan waktu memulihkan masing masing 16777216 dan 4194304 byte. SHA256 prefiks cocok. Kuota sisa kurang satu byte menahan salinan. Kuota tepat cukup. Parsial pendek, rusak, berganti atau bertaut, perubahan sumber, kehilangan hak serta slot direbut tertahan. Niat ambigu tidak diulang. Hasil rename diadopsi sekali.
* AC-3. Nilai SHA256 cocok dengan hashlib. Verifikasi mencatat metode, algoritme, jumlah byte, pembanding, pengamatan, versi, waktu UTC dan hasil. Selisih satu byte mengisolasi hasil dan mempertahankan sumber.
* AC-4. Tanpa izin, ukuran hanya menghasilkan status belum terverifikasi. Baca balik berizin atas versi yang sama mempertahankan inode dan mtime. Versi berubah tertahan. Tes Blood memastikan ETag multipart saja tetap lemah.

Tidak ada kriteria terlewat. Simulasi kuota tidak memenuhi disk nyata. ETag memakai metadata contoh. AT08, AT12, TF06 dan gerbang rilis produk belum dinilai.
