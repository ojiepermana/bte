# 014 · Verifikasi pengembangan

Mac arm64, macOS 27.3.1, Blood 0.0.23, Python 3.9.6. Direktori privat sementara untuk setiap percobaan. Leader Astra 6.3 menulis spesifikasi, implementasi dan uji. Architect Astra 6.3 xhigh memetakan alur. Pemeriksaan silang Sol 6.2 high memperjelas sumber lokasi, masa token, versi aktif dan sisa uji.

## Bukti aplikasi

| Kriteria | Langkah | Hasil |
|---|---|---|
| AC-1 | Simpan profil lewat IPC panels, jalankan probe pada file biasa dan buka kembali worker | PRAGMA user_version memberi 4. UID, alias, versi 1, waktu dan hasil baca tetap sama. Mode 0100 memberi Daftar gagal dan Baca berhasil. |
| AC-2 | trial lalu writeTest dengan konfirmasi salah, benar, lalu ganti objek ketika worker berhenti | Tanpa persetujuan tidak ada item. Tes dua byte selesai dengan verifikasi dan pembersihan. File pengganti tetap utuh dan nama sisa bertahan saat restart. |
| AC-3 | Putus profil sumber saat hold-copy, sambungkan dengan UID lain, periksa laci | Worker menahan publikasi. UID salah ditolak. Profil dengan UID sama memperoleh versi baru. Uji akun antrean juga memeriksa putus satu dari dua akun. |
| AC-4 | Coba tulis ke subfolder, ganti akar, batasi izin OS, lanjutkan pekerjaan lama | Tidak ada penerbitan. Hanya sumber baca saja dengan tujuan berizin berhasil disalin. Antrean tanpa bukti untuk akar terkelola tertahan. |
| AC-5 | Seret file di AppKit lalu setujui tanpa isian. Ulangi IPC dengan alias atau jumlah salah, versi berubah, token terpakai dan persetujuan sah | Seret meminta tinjauan baru. SELECT terhadap local_copies kosong dan folder tujuan kosong. Satu persetujuan sah menghasilkan 3.072.256 byte cocok. FTP ditolak. |

Tangkapan lokal sementara visual/panel.png, dialog.png dan answer.png memperlihatkan penanda produksi, mode baca saja, akun, tanggal dan operasi yang belum diuji. Kontrol native diuji dengan driver AppKit termasuk tombol Koneksi dan Uji koneksi. Gambar sementara tidak disimpan dalam Git.

## Investigasi

* [BUG-001](bugs/BUG-001.md) menyelaraskan fase pemeriksaan seret.
* [BUG-002](bugs/BUG-002.md) memisahkan daftar dari baca. Developer pertama mengidentifikasi kesalahan pada izin 0100. Dua investigasi Sol high hanya membaca atau menguji dalam direktori privat. Perbaikan ditulis di sesi utama.

## Pemeriksaan terpadu

Setelah perbaikan, Developer kedua Astra high dan Leader menjalankan `python3 tests/macos/connections.py` dengan hasil 0. Leader juga menjalankan `python3 tools/check.py btfs` (check, lint 0, build), `python3 tests/macos/panels.py` dan `python3 tests/macos/file_worker.py`. Semua keluar 0. Pemeriksaan migrasi mencakup cadangan v1, pemulihan setelah SIGKILL dan identitas profil v2 sampai v4. Fixture positif antrean memakai dua lokasi lokal karena endpoint jaringan belum dapat disahkan.

## Setelah review 733854f

Developer Astra high dan Leader memeriksa 8d1d884. Keempat perintah di atas keluar 0. [BUG-003](bugs/BUG-003.md) membuktikan dua sisa melalui IPC, dengan tombol riwayat diperiksa lewat kode. [BUG-004](bugs/BUG-004.md) menguji alias ganda, luring dan pemakaian ulang. [BUG-005](bugs/BUG-005.md) membuktikan folder dan sampel pilihan lewat AppKit. Ketiga investigasi Sol high bersifat baca saja. Leader menulis ketiga perbaikan.
