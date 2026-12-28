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

## Perbaikan setelah review 151149a

Pada b985c58, uji tambahan mereproduksi kelima temuan. Setelah perbaikan, `python3 tools/check.py` dan `python3 tests/macos/worker.py` keluar 0 pada sumber tetap. PID 8082 bertahan di latar dan 8104 memulihkan jeda.

* BUG-001 dan BUG-002. Niat tanpa pemeriksa eksternal selalu menahan perubahan, termasuk bukti satu byte dan bukti untuk objek lain. Hapus riwayat tetap menjaga bukti segmen dan bagian saat tidak ada niat terbuka. Klaim baca atas parsial atau tulis tetangga ditolak. Pencocokan hak memakai identitas objek, slot dan leluhur yang diuji dengan adapter Swift 006.
* BUG-003 dan BUG-004. Dua jendela otomatis mengambil snapshot setelah pemulihan tertunda 5,8 detik dan menerima jeda dari PID yang sama setelah proses berhenti sementara 6 detik. Keluar global menutup keduanya.
* BUG-005. Trigger penolakan transaksi membuktikan sesi dan referensi baru tidak aktif sebelum commit. Simulasi penolakan pencabutan tidak menghasilkan sukses. Uji tambahan dengan kunci penulis SQLite saat --save menghasilkan save-failed, mode recovery dan login-required sesudah restart dengan referensi sama. Pergantian referensi yang terhenti dapat menyisakan item Keychain tidak aktif.

Lihat [review](review-report.md) dan catatan [001](bugs/BUG-001.md), [002](bugs/BUG-002.md), [003](bugs/BUG-003.md), [004](bugs/BUG-004.md), [005](bugs/BUG-005.md).

## Perbaikan setelah review c7a7d1d

[BUG-006](bugs/BUG-006.md) menambah pemeriksaan hak setiap pekerjaan belum selesai terhadap identitas sumber akhir dan pemiliknya. Setelah SIGKILL pada commit migrasi, tanpa reservasi, dengan hak parsial saja atau dengan hak pemilik lain, marker tetap ada dan pekerjaan tetap aktif pada versi dan generasi 1. Mutasi ditolak. Hak sesuai mengizinkan pengambilan alih satu kali ke antre, versi dan generasi 2. Adapter 006 masih membuktikan hak generasi 1. Kedua variasi source_rights, regresi worker lainnya dan keempat target tools/check.py keluar 0 pada sumber yang sama.
