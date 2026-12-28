# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol high (author on gpt-6.3-astra)
**Scope**: 19 files, main eeabc15 vs origin/main 4b80e8f
**Verdict**: Changes requested

## Summary

BTFS menyimpan revisi profil lokal, memeriksa kebijakan saat menyalin dan meminta konfirmasi produksi. Pemeriksaan ulang di worker mencakup kedua sisi salinan. Pelaporan sisa uji, pemilihan sampel di subfolder dan keunikan alias masih perlu diperbaiki.

## Major

### 🟠 Sisa uji terdahulu hilang dari panel, `apps/btfs/connections.m:111`

**Problem**: Kueri mengambil satu nama terakhir dengan `LIMIT 1`. Jika dua uji di akar yang sama terputus sebelum pembersihan, database menyimpan dua nama tetapi pengguna hanya melihat yang terbaru. Setelah pengguna memeriksa item terbaru, panel terus menampilkan nama yang sama.

**Why it matters**: AC-2 meminta nama item yang belum dipastikan bersih dan petunjuk pemeriksaan manual. Pengguna kehilangan petunjuk untuk objek pertama setelah gangguan berulang.

**Suggested fix**: Sediakan akses ke semua nama yang belum dipastikan bersih, termasuk setelah perubahan versi dan restart. Tampilkan daftar atau riwayat berpaginasi dengan petunjuk pemeriksaan. Perluas skenario `residue` dengan dua interupsi pada akar yang sama dan periksa bahwa kedua nama dapat ditemukan setelah restart.

### 🟠 Alias produksi yang sama dapat merujuk ke dua akar, `apps/btfs/connections.m:87`

**Problem**: Penyimpanan memeriksa bentuk alias dan versi akar. Dua lokasi aktif dapat memakai alias yang sama. Skenario `tests/macos/connections.py:35` dan baris 36 menyimpan dua profil produksi bernama Arsip.

**Why it matters**: PRD BTFS bagian 4 mensyaratkan alias unik. Pada tinjauan dua lokasi produksi dengan nama sama, pengguna melihat dua label identik dan mengetik konfirmasi yang sama untuk tujuan mana pun.

**Suggested fix**: Periksa keunikan alias pada revisi aktif akar lain di transaksi konfigurasi. Pertahankan kemampuan menyimpan revisi baru untuk akar sendiri. Uji dua alias berbeda, penolakan duplikat dan pemakaian ulang alias setelah berganti nama.

## Minor

### 🟡 Pilihan file di subfolder hilang saat uji baca, `apps/btfs/panels.m:227`

**Problem**: Panel selalu mengirim akar profil dan mengosongkan nama jika tab terbuka di subfolder. Saat pengguna memilih file biasa di subfolder dan menekan Uji koneksi, worker menguji daftar akar dan melaporkan baca belum diuji.

**Why it matters**: Hasil AC-1 tidak mencerminkan folder dan sampel pilihan pengguna. Dua folder di akar yang sama dapat memiliki hak OS berbeda.

**Suggested fix**: Kirim direktori tab dan nama pilihan untuk pemeriksaan baca, cocokkan hasilnya dengan profil akar yang aktif dan sebutkan lokasi yang diuji. Pertahankan tujuan uji tulis sesuai pratinjau. Tambahkan pengujian AppKit untuk sampel subfolder yang memeriksa isi laporan.

## Strengths

- Pratinjau membekukan kebijakan kedua lokasi. Worker membandingkan ulang kebijakan setiap langkah dan menahan penerbitan saat akun putus.
- Jurnal uji menyimpan nama sebelum pembuatan. Pengujian penggantian objek memeriksa isi pengganti dan kelangsungan peringatan setelah restart.

## Test coverage

Review statis atas 19 berkas pada rentang yang diminta. `git diff --check 4b80e8f eeabc15` bersih. Bukti eksekusi macOS berasal dari development-report.md. Reviewer membaca skrip dan implementasi tanpa menjalankan ulang suite.

- AC-1 dan AC-2 mencakup persistensi versi, daftar dan baca terpisah, uji dua bagian, baca balik, pembersihan dan satu sisa. Pengujian native hanya memeriksa jumlah baris uji. Tambahkan pemeriksaan isi laporan dan beberapa sisa.
- AC-3 dan AC-4 mencakup putus sumber saat salinan aktif, penolakan UID lain, perubahan akar, hak OS, subfolder baca saja dan antrean lama.
- AC-5 mencakup seret AppKit tanpa isian, profil berubah, konfirmasi salah, pemakaian ulang token, salinan sah dengan pencocokan byte dan penolakan FTP melalui antrean lama.
