# Verifikasi worker BTFS 009

Astra menulis implementasi dan uji di thread utama berdasarkan [spesifikasi 0001](../../specs/btfs/0001-worker-file.md). Architect memeriksa integrasi. Pemeriksaan silang Sol memperjelas asal progres, PID jendela, urutan pemulihan dan masa hidup rahasia. Lingkungan macOS 27.3.1 arm64, Blood 0.0.23. Pengujian menggunakan profil privat sementara. Jalur lama hanya aktif dengan BTFS_DEMO=1.

## Verifikasi pada sumber 71781d1

| Kriteria | Langkah | Hasil teramati | Exit |
|---|---|---|---|
| AC-1 | file_worker.py, concurrent_launch dan windows | Enam peluncuran memberi satu PID. Bingkai salah ditolak. Jendela menampilkan permintaan paket kompatibel. UID asing lewat pengganti getpeereid | 0 |
| AC-2 | windows, slow_windows dan login | Dua jendela pulih setelah worker tertahan. Jeda transfer 7 tetap 18 byte versi 2 setelah keluar penuh. Saat latar aktif PID tetap hidup. Login hanya dengan izin tersimpan | 0 |
| AC-3 | wal, session_data dan transaction | Katalog 21 tabel. Dua panel dan cache tetap ada setelah riwayat dihapus. Perubahan profil baru tidak mengganti versi rencana. 400 transisi memberi WAL 1048576 byte. SIGKILL sebelum commit membatalkan jeda, setelah balasan mempertahankannya. Pemeriksaan koneksi mewajibkan foreign keys dan FULL | 0 |
| AC-4 | migration, source_rights, failed_upgrade, expired, wrong_claim | Kegagalan DDL, cadangan profil lain, versi asing, persetujuan kedaluwarsa, hak hilang dan staging berubah menahan perubahan. Setelah pemulihan sah, skema v2 dan integritas lulus | 0 |
| AC-5 | access dan external_effect | Dua akun terpisah. Rahasia sintetis tidak muncul di SQLite, log atau pratinjau. Hapus riwayat mempertahankan hasil, staging, bagian dan hak. Efek tanpa pemeriksa tetap ditahan | 0 |

Perintah lengkap `python3 tests/macos/file_worker.py` dan `python3 tools/check.py` keluar 0. Keempat target lulus dengan 23 tes BTE. Pemeriksaan lewat aksesibilitas dan tangkapan jendela sementara menunjukkan status Dijeda, Telemetri mati dan layar pemulihan tanpa kontrol mutasi. Jalur uji tidak menyentuh Keychain pengguna atau memasang LaunchAgent pengguna. Salah ketik selector di alat tangkap diperbaiki saat menulis uji. Kode balasan tunggu koneksi dipisahkan dari penolakan izin sebelum verifikasi ulang.

## Verifikasi setelah [BUG-001](bugs/BUG-001.md)

Developer Astra memeriksa sumber dan membangun BTFS secara terpisah. Debugger Sol mereproduksi pengantrean ulang saat masa izin habis. Keduanya hanya membaca dan menguji. Setelah perbaikan di thread utama, `python3 tools/check.py btfs` dan `python3 tests/macos/file_worker.py` keluar 0 termasuk login_expiry, pemeriksaan akun tidak berubah saat pemulihan tertahan, seluruh skenario di atas dan tiga titik penghentian migrasi.

## Perbaikan setelah tinjauan a54e0e7

[BUG-002](bugs/BUG-002.md) dan [BUG-003](bugs/BUG-003.md) direproduksi pada sumber d708655 sebelum diperbaiki. Setelah perbaikan, Developer baru menjalankan build mandiri dan pemeriksaan tujuan. Astra menjalankan seluruh file_worker.py dengan jendela nyata. Perintah keluar 0. Pergantian PID, penyambungan ulang dan perubahan versi tujuan lulus bersama skenario awal.
