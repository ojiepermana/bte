# Verifikasi worker BDSM di macOS

Spesifikasi [0001](../../specs/bdsm/0001-worker-unduhan.md) mengikat ketiga fitur. Astra menulis aplikasi melalui tugas implementasi terkoordinasi berdasarkan spesifikasi. Leader menulis pengujian dan menjalankan verifikasi di sesi utama. Profil uji privat dibuat ulang untuk setiap kasus. Tidak ada perubahan pada akun, Keychain atau pengaturan login pengguna.

## Pengamatan pada aplikasi

Perintah `python3 tests/macos/worker.py` membangun biner Blood, penguji batas native dan adapter reservasi 006. Dalam profil privat, perintah berikut membuktikan kontrak.

| Kriteria | Aksi | Hasil yang diamati |
|---|---|---|
| AC-1 | Enam klien `--status` serentak, pesan IPC salah, lalu dua jendela | Satu PID. Profil kosong. Pesan rusak tidak mengubah latar. Versi asing menampilkan “Pulihkan paket BDSM yang kompatibel”. Uji fungsi pemeriksa UID mengganti hasil getpeereid untuk pemilik, UID berbeda dan kegagalan. |
| AC-2 | AX menekan Jeda, Aktifkan mode latar dan Tutup, membuka ulang, menonaktifkan latar dan memilih keluar penuh | Jendela pertama boleh ditutup ketika jendela kedua aktif. Hanya penutupan terakhir tanpa latar meminta konfirmasi. PID bertahan saat latar aktif. Sesudah keluar penuh dan restart, unduhan 7 tetap Dijeda, versi 2, 18 byte. LaunchAgent dibuat di profil sementara, dijalankan dengan --login, dicabut dan percobaan berikutnya berhenti. |
| AC-3 | 400 permintaan jeda dan lanjut. SIGKILL di tengah transaksi lalu sesudah balasan | 400 peristiwa. WAL 1048576 byte. Versi dan event berubah bersama. PRAGMA integrity_check menghasilkan ok, foreign_key_check kosong. SQLite melaporkan 18 tabel melalui sqlite_schema. Saat membuka koneksi worker memeriksa FULL, foreign keys dan WAL sebelum menerima mutasi. |
| AC-4 | SQLite menolak CREATE TABLE events. SIGKILL terpisah sesudah penanda, sebelum dan sesudah commit | Kegagalan mengembalikan versi 1 dan menolak tulis. Cadangan utuh. Perubahan isi dengan ukuran sama, registri hilang, niat tanpa bukti, skema asing dan konflik katalog menahan mutasi. Setelah bukti dipulihkan versi 2 siap. |
| AC-5 | Dua akun, simpan lewat stdin, putus satu akun, periksa pratinjau, mulai ulang, lalu uji hapus riwayat | Rahasia sintetis tidak muncul pada keluaran atau database. Telemetri mati. Akun lain tetap tersedia sampai sesi selesai. Hasil, parsial, bukti dan reservasi tetap utuh. Pengganti API Security memeriksa layanan dan akun pada empat operasi. |

## Batas bukti

UI dijalankan dalam proses aplikasi nyata dengan driver AppKit. Tangkapan jendela khusus verifikasi bersifat sementara. Uji tidak masuk ulang ke OS. Uji sesi sementara tidak memerlukan akses ke Keychain pribadi. Pengiriman ke jaringan dan pengujian paket terpasang menunggu scope lanjutan.

## Hasil

PASS pada macOS 27.3.1 arm64, Blood 0.0.23 dan Python 3.9.6. Perintah `python3 tools/check.py`, `python3 tests/macos/worker.py` dan regresi `python3 tests/macos/verify.py` keluar 0. Pada verifikasi setelah perlindungan snapshot ditambahkan, PID 33722 bertahan di latar dan setelah restart PID 33802 memulihkan jeda. Upaya mengubah snapshot memicu penolakan SQLite. Percobaan awal runner memakai nama biner dan folder yang sama. Pemisahan nama memperbaiki runner tanpa mengubah kriteria.
