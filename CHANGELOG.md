# Changelog

Catatan perubahan mengikuti [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Added

* [Staging lokal BTE](docs/scope/025-bte-staging-lokal/final-report.md) menghitung ruang per file aktif dan memulihkan unggahan dari salinan privat yang sudah diperiksa. Pengujian memakai server lokal. Integrasi BTFS dan aktivasi layanan produksi tetap terpisah.

* [Antrean BDSM](docs/scope/024-bdsm-antrean-dan-batas-laju/final-report.md) menjalankan tiga unduhan sekaligus secara bawaan. Anda bisa mengatur kuota masuk dan keluar, memilih jam pengiriman dan mendahulukan unduhan. Worker menghormati waktu tunggu server dan mencoba kembali GET yang aman sampai lima kali.

* [Inventaris lokal BTFS](docs/scope/017-btfs-inventaris-dan-operasi-file/final-report.md) menampilkan hasil lengkap atau parsial, pengecualian dan total pilihan. Anda dapat memeriksa checksum, membuat folder, mengubah nama dan meninjau penghapusan permanen satu item pada profil yang mengizinkan.

* [Koneksi lokal BTFS](docs/scope/014-btfs-izin-dan-koneksi/final-report.md) menyimpan versi izin setiap folder. Anda dapat menguji baca dan tulis secara terpisah serta menelusuri sisa uji. Profil produksi dimulai dalam mode baca saja. Saat menulis ke produksi, tinjau rencana lalu ketik alias dan jumlah item.

* [Pemulihan HTTP BDSM](docs/scope/013-bdsm-segmen-dan-pemulihan/final-report.md) mengambil hanya bagian yang kurang saat sumber dan revisi cocok. Panel Kelola memungkinkan Anda menjeda beberapa unduhan, mengubah prioritas, mencoba lagi dan memilih apakah bagian yang dibatalkan tetap disimpan.

* [Kendali BTE](docs/scope/012-bte-kendali-dan-jadwal/final-report.md) menjaga jeda dan pembatalan saat worker berganti. Konsumen dapat membatasi lalu lintas per arah, memberi giliran kepada pekerjaan lama dan menunda percobaan ulang sampai aman.

* [Dua panel BTFS](docs/scope/011-btfs-salin-antarpanel/final-report.md) memulihkan tab dan pilihan saat dibuka ulang. Anda bisa meninjau arah, nama dan kebutuhan ruang sebelum menyalin satu file lokal. Laci menampilkan hasil verifikasi meski tab sumber sudah ditutup.

* [Unduhan publik BDSM](docs/scope/010-bdsm-unduhan-pertama/final-report.md) memungkinkan Anda meninjau beberapa URL, memilih nama dan folder lokal, lalu membuka lokasi hasil di Finder. Jika nama sudah terpakai, file lama tetap utuh.

* [Worker BTFS](docs/scope/009-btfs-worker-file/final-report.md) menyimpan jeda dan progres saat aplikasi ditutup. Anda bisa memilih mode latar, meninjau diagnostik tanpa path privat dan menghapus riwayat tanpa menghapus file. Worker menahan perubahan bila bukti sesi tidak cocok.

* [Worker BDSM](docs/scope/008-bdsm-worker-unduhan/final-report.md) mempertahankan jeda dan progres setelah aplikasi dibuka kembali. Anda bisa memilih mode latar, meninjau diagnostik tersamarkan dan menghapus riwayat tanpa menghapus berkas. Worker menahan perubahan bila bukti pemulihan belum lengkap.

* [Salinan lokal BTE](docs/scope/007-bte-salin-lokal/final-report.md) melanjutkan bagian yang terbukti utuh setelah proses berhenti. Baca balik berizin memeriksa versi akhir dan mengisolasi isi yang berbeda tanpa menghapus sumber.

* [Reservasi lokal BTE](docs/scope/006-bte-reservasi-dan-konflik/final-report.md) melindungi pembaca, parsial dan nama akhir setelah restart. Adapter macOS menghentikan publikasi jika slot direbut.

* [Daftar contoh BDSM dan BTFS](tests/macos/README.md#daftar-contoh-dan-aksesibilitas) mendukung navigasi keyboard, aksi pembaca layar, dua tema, pembesaran teks dan mode minim gerak. Kedua host hanya merender baris terlihat dan membatasi pembaruan angka.

* [Jurnal pekerjaan BTE](README.md#jurnal-pekerjaan-bte) memulihkan progres per tujuan, menolak penulis lama dan membedakan retry aman dari hasil yang harus diperiksa.

* [Kontrak BTE](README.md#kontrak-transfer-bte) menghitung biaya per rute, menolak alias dan membekukan rencana per revisi tanpa menulis data pengguna.

* [Pemeriksaan workspace](README.md#pemeriksaan-workspace) melaporkan target dan tahap yang gagal. BTE bisa diuji secara luring tanpa UI.

* Pengembang dapat menjalankan [uji kelayakan macOS](tests/macos/README.md) untuk membuka dua desktop Blood UI dan memeriksa catatan SQLite masing masing setelah restart.
* Konsumen tanpa UI menguji pembacaan di atas 4 GiB, pembatalan dan kegagalan tulis melalui FFI.
