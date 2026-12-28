# 0002. Salin lokal antarpanel

**Date**: 2026-12-28
**Status**: Accepted

## Summary

Anda dapat memilih satu file biasa di salah satu panel dan memeriksa dampaknya sebelum menyalin. Worker menjaga sumber dan memeriksa isi hasil. Membuka ulang panel hanya memulihkan navigasi.

## Context

BTFS pada macOS sudah mempunyai worker tunggal dan host Blood UI. Arah dapat berubah setiap kali pengguna memilih panel. Lokasi yang tampak sama bisa menunjuk objek berbeda saat konfirmasi.

## Requirements

Sebagai pengguna saya ingin mengetahui tujuan dan dampak yang tepat sebelum menyalin.

* AC-1. Panel aktif menentukan arah. Tukar dan mulai ulang memulihkan tab, lokasi, posisi gulir, filter, urutan, pilihan, riwayat, bookmark serta pasangan favorit dengan arahnya tanpa transfer.
* AC-2. Tombol, keyboard dan seret ke panel lain membuka tinjauan yang sama. Menutup tab tidak membatalkan pekerjaan.
* AC-3. Simulasi tidak menulis. Kartu menjelaskan seluruh dampak lokal dan nilai yang belum diketahui. Alias, hak kurang, ruang kurang dan perubahan material menahan konfirmasi.
* AC-4. Satu persetujuan menghasilkan paling banyak satu salinan terverifikasi. Sumber utuh. Laci menampilkan file, tujuan dan hasil worker setelah buka ulang.

## Options considered

1. Menyalin dari jendela lebih singkat tetapi kehilangan pengawasan worker saat tab ditutup.
2. Menggunakan worker dan adapter lokal host menjaga siklus hidup pekerjaan. Biayanya ialah menerjemahkan kontrak 007 ke FFI macOS karena contoh Swift mengikat folder input dan output.

## Decision

Pilihan kedua. Gunakan kontrol AppKit dari Blood UI mengikuti pola host desktop. Gunakan SQLite sistem, registri 006 dan pemeriksaan isi 007 dengan CommonCrypto. Tanpa layanan atau kredensial tambahan.

## Rationale

Satu penulis dapat menolak konfirmasi lama dan mencatat hasil meski panel sudah berubah. Membekukan nama sebelum konfirmasi mencegah perubahan diam diam saat konflik.

## Feature design

| Entitas | Kunci dan hubungan | Nilai wajib |
|---|---|---|
| Ruang kerja | Satu per profil, id 1 | Versi perubahan dan JSON dua panel, sisi aktif, tab aktif per sisi, daftar bookmark dan pasangan berarah |
| Tab | Indeks dalam panel | Folder, urutan, filter, posisi, nama pilihan atau kosong, riwayat dan indeks |
| Simulasi | Satu token acak dalam memori worker | Versi ruang, arah, dua lokasi, identitas dan revisi file, nama final, ukuran, izin dan batas waktu |
| Salinan lokal | Satu baris per token unik | Snapshot, keadaan dan alasan atau bukti SHA256 bila tersedia |

Tambahkan dua tabel ruang kerja dan salinan secara atomik setelah pemeriksaan katalog v2. Periksa juga katalog v3. Pertahankan data lama. Hentikan worker sebelum memulihkan cadangan konsisten menggunakan paket yang cocok.

| Aksi IPC v1, UID sama | Sumber nilai dan hasil | Penolakan |
|---|---|---|
| Baca dan simpan | JSON dari kontrol panel, versi pembanding dari worker. Daftar lokal dari folder yang dipilih | Versi lama, pesan salah atau profil dalam pemulihan |
| Tinjau | Pilihan panel aktif, UID lokal, satu tujuan wajib, mode Salin manual tanpa profil, nama baru bernomor jika perlu. Metadata dari stat, izin sistem dan ruang bebas dari volume tujuan | Tautan simbolis, alias, folder tidak tersedia, nama tak aman |
| Setujui | Token sekali pakai selama lima menit. Hitung ulang fakta material dan kapasitas. Perubahan pilihan membatalkan token | Kedaluwarsa, perubahan, konflik hak atau kurang ruang meminta tinjauan baru |
| Laci | Snapshot pekerjaan dan hasil verifikasi dari worker | Putus koneksi ditampilkan tanpa mengulang perintah |

Kartu menyatakan satu file lengkap tanpa folder atau pengecualian, byte logis dan ruang untuk satu bagian yang menjadi hasil. Tampilkan konflik, sumber tetap, tanpa timpa atau hapus, baca balik, laptop aktif, lalu lintas jaringan dan API nol, biaya yang tidak tersedia, tanpa jadwal atau batas laju dan tanpa lanjut otomatis. Tampilkan alasan blokir dengan teks.

Mulai di folder rumah dengan kiri aktif. Pilih folder lewat dialog sistem. Tukar membawa fokus bersama tab. Seret mengaktifkan panel asal, ⌘K membuka kartu yang sama. Tahan daftar parsial. Batasi ke volume lokal teridentifikasi. Ikat perangkat dan inode kedua direktori dari deskriptor pada tinjauan, periksa kembali saat persetujuan dan publikasi. Tolak alias sebelum mencari nama kosong menurut sistem berkas, mulai dari 2 sebelum ekstensi. Hitung satu hasil baru dan nol dilewati, satu kali tulis dan dua kali baca, margin lokal nol tanpa staging tambahan.

Worker membuka direktori tanpa mengikuti symlink. Gunakan hak baca sumber dan hak eksklusif bagian serta slot tujuan sesuai format 006. Pada konfirmasi catat pekerjaan sebelum menyalin. Periksa identitas, versi, hak dan isi sebelum publikasi eksklusif pada volume tujuan. Kesalahan atau interupsi dengan hasil tidak pasti tetap memerlukan pemeriksaan tanpa mengulang otomatis. Jangan mencatat path di diagnostik.

## Build plan

1. Migrasikan penyimpanan dan hubungkan pilihan dua folder lewat tinjauan ke satu hasil nyata di laci, AC-1 sampai AC-4.
2. Lengkapi navigasi, tukar, pintasan dan seret. Uji pemulihan keadaan dan penutupan tab pada jendela nyata, AC-1 dan AC-2.
3. Uji simulasi tanpa perubahan data, izin ditolak, kapasitas terbatas, alias, revisi berubah dan nama yang direbut. Bandingkan byte serta bukti setelah restart, AC-3 dan AC-4.

## Consequences

Pekerjaan terpisah dari tab. Gangguan perlu diperiksa manual. Folder tujuan harus mendukung publikasi eksklusif.

## Follow-up

Koneksi remote, inventaris rekursif, banyak tujuan dan staging lintas layanan mengikuti scope berikutnya.
