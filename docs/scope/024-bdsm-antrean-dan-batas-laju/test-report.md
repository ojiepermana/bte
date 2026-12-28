# 024 · Uji akhir

Revisi `72d9f2af08a28e8ba6c3b67bb8c9aee741acaa70`, main. Kode sama dengan 4e72c95. macOS 27.3.1 arm64, Blood 0.0.23 (#d1b78d0b), Python 3.9.6, Apple Clang 21.0.0, Swift 6.4.4 dan SQLite 3.54.0. Semua perintah utama keluar 0. Profil sementara privat, HTTP loopback dan data sintetis. Tidak ada koneksi akun atau layanan produksi.

## Tester independen Sol 6.2 medium

| Perintah | Harapan dan hasil |
|---|---|
| `python3 -B tests/macos/verify_dependencies.py` | AC-5. Tiga kelompok lulus. Bobot 1, 45, 75 dan 100 diterima. Dua belas graf salah dan empat hasil tautan pustaka salah ditolak. |
| `python3 -Bu tests/macos/verify.py` | AC-5. Satu sisi probe ke inti berbobot 75, inti tanpa dependensi, skipped=0. Hanya libSystem.B.dylib. Blood 39 lulus termasuk 36 cache, 0 gagal, dilewati atau ditolak. Lint bersih. Penanda 101 dan 202 bertahan, kedua host menolak pecahan dan basis rusak. AX selesai di kedua aplikasi. |
| `python3 -Bu tests/macos/workspace.py` | Dua klon bersih lulus seluruh target, masing masing menjalankan 33 tes inti tanpa dilewati. Ketiga injeksi sintaks salah keluar 1 sesuai harapan. Host saudara tetap lulus. Inti lulus tanpa UI. |
| `python3 -Bu tests/macos/queue024.py` | AC-1 hingga AC-4 lulus. Tiga unduhan, prioritas, giliran keempat, jeda manual dan restart. Migrasi 3 ke 4 pulih. Dua pengiriman dan dua per tujuan, penolakan revisi, jaringan berbayar, daya, jam berulang dan hilang, 73 jam luring. |

Worker menerima file 32.768 byte dalam 2,375 detik dengan kuota global 16.384 dan per file 8.192 byte per detik monoton. Jeda dan lanjut pada detik yang sama mempertahankan debit. Baca balik memakai sisa unduh dan unggahan memakai anggaran terpisah. Pengiriman diuji lewat kebijakan native dan pekerjaan SQLite sintetis. Beban gabungan pada layanan nyata menunggu 026.

GET kedua sesudah 429, 503 bertanggal dan timeout berjarak 3,052, 3,276 dan 2,427 detik. Lima jeda saat layanan terus gagal adalah 1,532, 2,560, 4,272, 8,353 dan 16,167 detik. Tidak ada permintaan ketujuh. Slot host turun sampai satu. Menunggu jaringan atau login termasuk 401 dan 403 paralel mempertahankan jatah.

## Regresi tambahan Leader

* `python3 -Bu tools/check.py` meluluskan BTE, BDSM, BTFS dan workspace. `blood test` melaporkan 39 lulus, tiga dieksekusi, 36 dari cache dan skipped=0.
* `python3 -Bu tests/macos/worker.py` dan `python3 -Bu tests/macos/download.py` meluluskan pemulihan migrasi, akses terisolasi, IPC, jendela, kontrol, validasi lokal dan publikasi.
* `python3 -Bu tests/macos/segments.py` meluluskan 16 koneksi global dengan delapan per host saat batas file diatur ke 18. Interupsi disk, volume, tidur, konflik dan pengulangan aman lulus. Hasil 4.294.967.313 byte dalam 4.097 rentang memiliki SHA256 `598ed4806786fa423bd802d9dee7bc5ae76592536700bcae63b5e5523553f1c1`.
