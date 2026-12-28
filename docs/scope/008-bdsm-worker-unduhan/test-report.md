# 008 · Hasil pengujian worker unduhan

**Lulus AC-1 sampai AC-5** sesuai [spesifikasi 0001](../../specs/bdsm/0001-worker-unduhan.md). Tester menjalankan rangkaian yang telah ditinjau sebagai subagen terkoordinasi. Semua pengujian berjalan berurutan dari root pada sesi grafis macOS 27.3.1 arm64 dengan Blood 0.0.23, Python 3.9.6, Apple Clang 21.0.0, Swift 6.4.4 dan SQLite 3.54.0.

## Revisi dan perintah

Pada cabang `main`, `git status --short --branch`, kedua diff lokal dan `git ls-files --others --exclude-standard` menunjukkan salinan bersih saat mulai. Sesudah uji hanya laporan ini yang baru. `git merge-base b9749a8 HEAD` menghasilkan `b9749a81cb613df19b3e2e196489959f13cbc7c6`. `git diff b9749a8 HEAD --stat` mencakup 28 berkas. HEAD `a9c6076f7b2d2b7d213c62a947b46251168a1287` hanya menambah catatan tinjauan dan centang terhadap sumber yang disetujui `09dc0bd53d1b398d05e83d75ad68d9727450a309`.

| Perintah | Kode keluar | Harapan dan hasil |
|---|---|---|
| `python3 tools/check.py` | 0 | Keempat target lulus pemeriksaan dan lint. BTE lulus 23/23, kedua host dan probe berhasil dibangun. |
| `python3 tests/macos/worker.py` | 0 | Proses worker, soket, SQLite, adapter reservasi 006 dan jendela AX menjalankan skenario AC-1 sampai AC-5 di bawah. |
| `python3 tests/macos/verify.py` | 0 | Regresi lulus 27/27 dengan 26 hasil dari cache. Kedua jendela contoh membaca kembali penanda 101 dan 202, menolak pecahan dan berkas rusak, lalu menuntaskan navigasi AX. Jurnal melanjutkan tujuan pertama pada 72/100 dan mempertahankan sumber. |
| `python3 tests/macos/workspace.py` | 0 | Dua salinan HEAD lulus dan tetap bersih. Kesalahan sintaks yang disengaja menggagalkan target terkait dengan kode 1. Host saudara tetap lulus. BTE lulus sendiri setelah UI dilepas dari salinan uji. |
| `git diff --check b9749a8 HEAD` | 0 | Pemeriksaan seluruh perubahan selesai tanpa temuan spasi. |

## Bukti penerimaan

| Kriteria | Harapan | Pengamatan dari worker.py |
|---|---|---|
| AC-1 | Satu worker per pengguna, pesan salah ditolak sebelum perubahan. | Enam klien bersamaan menerima satu PID dan antrean kosong. Sembilan pesan rusak atau beda versi ditolak, PID dan pilihan latar tetap sama. Simulasi UID menerima pemilik, menolak pengguna lain dan kegagalan identifikasi. Jendela meminta paket kompatibel dan mempertahankan soket versi lain. |
| AC-2 | Jendela mengikuti pilihan latar dan login, jeda bertahan saat keluar. | Dua jendela bertahan saat pemulihan lambat dan status terlewat, lalu membaca PID yang sama. Menutup satu jendela mempertahankan yang lain. Mode latar menjaga worker hidup. Jendela terakhir menawarkan batal atau keluar. Setelah keluar penuh dan restart, unduhan 7 tetap dijeda pada 18 byte versi 2. LaunchAgent privat hanya muncul setelah izin, dapat memulai worker, lalu dihapus saat dicabut. Peluncuran berikutnya berhenti tanpa soket. |
| AC-3 | Transaksi dan data privat tetap konsisten setelah penghentian paksa. | Skema v2 memuat 18 tabel. Sebanyak 400 perubahan menghasilkan 400 peristiwa dengan WAL 1.048.576 byte. Basis data, jurnal, memori bersama, kunci, soket dan area kerja hanya dapat diakses pemilik. SIGKILL sebelum commit membatalkan jeda tanpa balasan atau peristiwa. Sesudah balasan, jeda dan progres cocok dengan peristiwa terakhir saat dibuka kembali. Pemeriksaan integritas, relasi dan mode WAL lulus. |
| AC-4 | Cadangan mendahului migrasi. Perubahan ditahan sampai bukti cocok. | Penghentian pada penanda, migrasi dan commit mempertahankan cadangan v1 yang utuh. Isi parsial berubah, registri hilang, hak baca saja, jalur keliru, konflik skema dan versi 99 menahan mutasi. Setelah bukti sesuai, v2 siap dengan riwayat tersimpan. Dengan dan tanpa parsial, hak sumber hilang atau pemilik salah menahan pekerjaan aktif pada generasi 1. Sesudah hak dan pemilik cocok, pekerjaan kembali mengantre pada generasi 2. Niat publikasi yang belum terverifikasi tetap tertahan pada ketiga variasi bukti. |
| AC-5 | Akses per akun terisolasi, diagnostik aman, hapus riwayat mempertahankan bukti. | Pengganti API Keychain memeriksa layanan dan akun untuk simpan, baca dan cabut, termasuk kegagalan simpan dan pencabutan. Putus akun pertama mempertahankan sesi kedua hingga restart lalu meminta autentikasi ulang. Telemetri mati. Pratinjau menyamarkan sumber dan parameter sensitif. Nilai rahasia sintetis tidak muncul pada keluaran atau berkas SQLite yang diperiksa. Riwayat kosong sesudah dihapus, sedangkan hasil, parsial, reservasi, sidik segmen dan bukti bagian tetap ada. |

## Batas uji

Seluruh perintah wajib lulus tanpa kasus yang dilewati. SQLite memakai direktori sementara privat. Uji memakai data sintetis dan menyimulasikan hasil pemeriksaan UID lintas pengguna serta API Keychain. Uji login menjalankan argumen LaunchAgent secara terisolasi. Login OS melalui paket terpasang, kredensial pribadi dan pengiriman ke layanan eksternal berada di luar pengujian ini.
