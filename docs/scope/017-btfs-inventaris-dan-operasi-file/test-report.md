# 017 · Uji penerimaan lokal

Tester Sol 6.2 medium menjalankan enam perintah pada 25eb03a96561df8f6220250fd19f40bbfc7ccd40. Hanya laporan review berubah sejak 9126b9a. macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6, Apple Clang 21.0.0. Semua profil dan data sintetis dalam direktori privat.

| Perintah | Keluar | Hasil |
|---|---|---|
| `python3 tools/check.py` | 0 | Empat target lulus. BTE 33/33. |
| `python3 tests/macos/inventory.py` | 0 | AC-1 dan AC-2. AppKit menampilkan filter, dua file unik tujuh byte dan tinjauan subset Salin setelah batal. Halaman hilang, symlink, konflik nama, revisi berubah dan folder tertutup menghasilkan pengecualian. Sebanyak 9.301 entri pada 300 tingkat selesai dengan IPC maksimum 0,074 detik. |
| Skrip inventaris yang sama | 0 | AC-3 dan AC-4. Ukuran dan SHA256 cocok. Buat folder, rename dan hapus berhasil. Akar, jalur keluar, revisi lama, perubahan hak, token salah, pengulangan dan reservasi setelah SIGKILL ditolak. |
| `python3 tests/macos/connections.py` | 0 | Izin dan persetujuan produksi pada profil simulasi, panel serta antrean lama. |
| `python3 tests/macos/panels.py` | 0 | Salin, konflik, restart, interupsi dan panel asli. |
| `python3 tests/macos/file_worker.py` | 0 | Migrasi, pemulihan dan kendali worker. |
| `python3 tests/macos/workspace.py` | 0 | Dua klon HEAD bersih. Tiga kesalahan sintaks yang disengaja terdeteksi. |

Astra menjalankan tambahan driver sementara lewat `python3 -B` pada biner asli, keluar 0. Dengan fixture native dari inventory.py, pilih anak.txt lalu tekan Hapus. Baca teks dialog melalui subview AppKit. Alias Sumber, UID, lokasi, satu item, tiga byte, sifat permanen, keterangan pemulihan dan tombol Batal terlihat. Keluar sebelum menyetujui. Isi tetap 123.

## Pemeriksaan tambahan di luar 017

`python3 tests/macos/verify.py` **gagal**, keluar 1 pada baris 72. Uji lama probe 001 mensyaratkan 45 referensi. `blood map --deps probe bte` menghasilkan 75 dengan skipped=0 pada 8c5bb5a dan 25eb03a. Git menunjukkan tidak ada perubahan probe, BTE, lock, manifest workspace atau skrip ini. Dalam klon sementara, salinan pembanding dengan angka baseline 75 keluar 0, termasuk 37/37 tes Blood, restart, jurnal dan AX complete. Hasil pembanding tidak mengubah kegagalan skrip asli. Penyesuaian uji probe berada di luar scope ini.

TF03 dan TF04 hanya mencakup profil lokal. TF05 mencakup inventaris lokal, TF07 jumlah unik dan revisi, TF13 reservasi format bersama. Tidak ada klaim sesi layanan eksternal, banyak tujuan atau dua produk terpasang. Lihat 022, 029 dan 035.
