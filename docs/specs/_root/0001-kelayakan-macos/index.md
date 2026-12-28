# 0001. Kelayakan Blood pada Mac

**Date**: 2026-12-28
**Status**: Accepted

## Summary

Dengan satu toolchain, pengembang dapat melihat dua jendela yang membuka kembali catatan masing masing dan menguji panggilan native dari konsumen tanpa UI. Bukti ini hanya berlaku untuk mesin yang diuji.

## Requirements

Pengembang perlu mengetahui apakah host desktop dapat berdiri sendiri dan apakah operasi lokal bisa berhenti dengan aman.

* AC-1. Satu workspace Blood 0.0.23 membangun BDSM dan BTFS secara terpisah di macOS 15+ arm64. Sistem melihat jendela Blood UI milik masing masing proses.
* AC-2. Pada proses baru setiap host membaca nilai lama miliknya dari berkas SQLite 3 terpisah sebelum menulis. Uji membedakan nilai dan menolak basis data rusak.
* AC-3. Konsumen paket nonvisual berjalan tanpa kedua desktop dan tanpa mengimpor UI. Catat versi mesin, alat, perintah dan hasil termasuk kegagalan.
* AC-4. Melalui FFI (panggilan fungsi C dari Blood), baca penanda nyata pada posisi 4294967313 byte. Buktikan hasil utuh serta pembatalan setelah kemajuan pertama. Tidak ada panggilan balik setelah operasi berakhir.
* AC-5. Catat kepemilikan memori, validasi host, lisensi dan batas distribusi. Singkirkan TLS dan kriptografi bawaan Blood dari jalur produksi.

## Decision

**Chosen option**: Pilihan 2, tiga program lokal dan pembungkus C tipis. Gunakan SQLite sistem dan file sementara berlubang (ruang kosong tidak perlu diisi).
**Implementation skills**: Panduan Blood dalam toolchain 0.0.23, share/skill.

## Feature design

**Data model sketch**

| Entitas | Kunci | Isi wajib | Relasi |
|---|---|---|---|
| Catatan uji | Satu kunci tetap per basis data | Penanda bilangan bulat berbeda per host | Satu per aplikasi, tanpa kunci asing |

**API surface** dan **Value sourcing**

| Aksi lokal | Masukan dan sumber | Hasil | Kegagalan |
|---|---|---|---|
| Buka desktop | Identitas tetap dari target, direktori kerja privat dari pelaksana | Judul sesuai target, nilai lama dari SELECT atau tanda baru bila kosong | SQLite gagal atau jendela tidak muncul, uji gagal |
| Jalankan konsumen | Offset 64 bit dari Blood, penanda sintetis beberapa byte, keputusan lanjut atau batal dari callback (fungsi yang dipanggil kembali oleh C) | Jumlah byte dan panggilan dari pembacaan, status akhir dari C | I/O gagal, hasil pendek tak terduga atau panggilan tambahan menggagalkan uji |

**State transitions**. Buka file, baca bertahap, teruskan atau batalkan, tutup, kembali. Callback sinkron meminjam konteks hanya selama panggilan. C tidak menyimpan alamat dan tidak memulai utas.

**Key invariants**. Inisialisasi sekali. Restart tidak menimpa nilai lama. Pembatalan menghentikan pembacaan berikutnya. Percobaan ulang memakai file uji baru.

**Security model**. Pelaksana lokal menggunakan direktori sementara khusus tanpa data pengguna, jaringan, rahasia atau layanan eksternal. Tidak ada migrasi data produk.

**Critical test scenarios**

* AC-1, AC-2. Amati jendela berdasarkan PID, tutup, ubah penanda melalui SQLite dan buka kembali. Periksa kedua file secara independen. Coba file rusak.
* AC-3, AC-4. Dengan desktop berhenti, periksa dependensi dan bandingkan hasil lengkap dengan pembatalan dan isi penanda. Batasi waktu tunggu proses.
* AC-5. Periksa sumber dan catatan risiko sebelum menyimpulkan kelayakan.

## Build plan

1. Bangun satu host sampai restart dengan skema uji, lalu ulangi untuk host kedua (AC-1, AC-2).
2. Jalankan konsumen tanpa UI sampai panggilan native selesai, lalu batalkan pada potongan pertama (AC-3, AC-4).
3. Otomatiskan pemeriksaan positif dan negatif. Rekam versi, hasil dan batas bukti (AC-1 sampai AC-5).

## Consequences

Kegagalan berulang menahan jalur terkait. Untuk membatalkan percobaan, hentikan proses uji dan buang hanya direktori sementara miliknya. Kode percobaan dapat dilepas tanpa migrasi.

## Follow-up

Kualifikasi backend, paket final dan B01 sampai B05 tetap terpisah. Konvensi Blood tingkat root menunggu scope 002.

## Rationale

[Latar dan alternatif](rationale.md)

## Protokol bukti

* Pelaksana membuat direktori privat. Gunakan bdsm.sqlite3 dan btfs.sqlite3 dengan nilai awal 11 dan 22. Ganti dari luar menjadi 101 dan 202. Periksa keluaran baca, isi akhir kedua file dan keutuhan file rusak. Amati PID dan jendela pada layar dalam 20 detik per peluncuran. Gunakan judul tetap BDSM dan BTFS dari kode, karena sistem dapat menyembunyikan judul dari pengamat.
* Periksa impor transitif paket lokal BTE serta pustaka yang ditautkan. Catat versi, status keluar dan gejala gagal.
* C memiliki buffer lokal dan menulis ABCD di offset tetap serta WXYZ di posisi 17. Blood memasok offset baca dan memeriksa hasil dua potongan dua byte. Batal menghasilkan hanya AB dan satu callback. C mengakhiri masa pinjam konteks lokal saat kembali. Periksa jumlah baca dan callback serta ketiadaan jalur yang menyimpan callback.
* Tinjau impor dan tautan untuk TLS dan kriptografi, sumber lisensi dan syarat verifikasi nama host serta kunci sebelum distribusi.
