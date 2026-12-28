# Penerimaan 003

Tester Sol medium menguji main `a34812d7cdd131fd7390517c9234bc844eaedb24` pada macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6, Apple Clang 21, Swift 6.4.4 dan SQLite 3.54.0. Sejak persetujuan 84f2baa hanya catatan review dan centang yang berubah.

| Perintah | Keluar | Bukti teramati |
|---|---|---|
| `python3 tools/check.py` | 0 | Empat target lulus, lint bersih, 11 dari 11 tes BTE lulus tanpa dilewati atau ditolak. |
| `python3 tests/macos/workspace.py` | 0 | Dua klon HEAD bersih dan BTE terisolasi lulus. Tiga kesalahan sintaks buatan keluar 1 sesuai harapan. Host sehat tetap lulus. |
| `BLOOD_NO_VERDICT_CACHE=1 python3 tests/macos/verify.py` | 0 | 11 tes lulus. Probe hanya menautkan libSystem. Batas file menghasilkan 0 callback dan keluar 1. Empat jendela muncul. Nilai awal 0 menjadi 101 dan 202 saat restart. Kedua host menolak 101.5 serta SQLite rusak tanpa mengubah data di direktori sementara privat. |
| `blood run probe.main` | 0 | Offset 4294967313 memberi 2 baca dan 2 callback, lalu 1 dan 1 saat batal. Semua pemeriksaan kontrak pada probe lulus. |
| `git diff --check e57e423...HEAD` | 0 | Tidak ada kesalahan spasi. |

## Kriteria lulus

* AC-1. Adapter 7 dan empat versi mayor diperiksa. Versi berbeda ditolak.
* AC-2. Hard link nyata ditolak. Revisi dan isi pengganti dengan ukuran sama, bukti kosong, perubahan profil, akun, endpoint, volume dan waktu di luar izin menahan operasi.
* AC-3. Pratinjau lokal 4 byte, empat arah, izin, nol dan nilai tak diketahui, konflik, ruang, luapan serta batas 59 dan 60 sesuai harapan.
* AC-4. Dua klaim 60 byte tertahan pada 100 dan lolos pada 120. Dua unggahan membutuhkan dua koneksi. Tujuan ganda ditolak. Replay memakai ID 42. Perubahan aturan menghasilkan ReusedId dan salinan lama tetap utuh.

[Suite](../../../packages/bte/contract_tests.blood) dan [probe](../../../apps/probe/main.blood) memakai bukti host sintetis untuk rute remote. B05 dan TF01 menunggu kandidat paket.
