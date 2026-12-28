# 0004. Inventaris dan operasi file lokal

**Date**: 2026-12-28
**Status**: Accepted

## Summary

Anda bisa mencari di folder aktif, mengetahui bagian yang belum terbaca dan meninjau satu perubahan sebelum menyetujuinya.

## Context

Panel 0002 mengenal satu file. Daftar nama saja tidak membuktikan semua halaman telah tiba atau isi tetap sama. Profil 0003 dan reservasi 006 harus tetap berlaku sesudah pencarian.

## Requirements

Sebagai pengguna dua panel saya ingin meninjau cakupan hasil dan menghindari perubahan pada file yang salah.

* AC-1. Tampilkan akar, akun, halaman, cakupan rekursif, status, nama, pola, jenis, ukuran dan waktu. Bedakan hasil kosong dari pengecualian. Tampilkan benturan nama dan lewati symlink.
* AC-2. Batal, halaman salah atau hilang, folder tak terbaca dan perubahan saat pemindaian menghasilkan daftar parsial. Pertahankan pilihan yang sah. Pilih seluruh hasil hanya setelah lengkap. Hitung file dan byte sekali bila induk serta anak dipilih. Hanya subset Salin yang ditinjau ulang boleh lanjut dari hasil parsial.
* AC-3. Tampilkan atribut, path tersamarkan yang bisa disalin dan SHA256 sesuai kemampuan. Jangan menjalankan isi. Sediakan buat folder, ubah nama dan hapus eksplisit terpisah dari transfer dan Mirror. Sebelum hapus tampilkan lokasi, akun, jumlah, byte dan kemungkinan pemulihan.
* AC-4. Tahan mutasi di semua pintu bila menyasar akar, keluar batas, revisi berubah, izin kurang, reservasi berkonflik atau hak eksklusif tidak tersedia. Produksi memerlukan persetujuan baru sesuai 0003 dan persetujuan khusus untuk hapus.

## Options considered

1. Filter langsung di panel mudah dibuat tetapi klien dapat mengaku sudah menerima semuanya.
2. Sesi singkat di worker memungkinkan pemeriksaan ulang dengan biaya memori dan pembacaan metadata.
3. Katalog persisten mempercepat pencarian ulang tetapi membutuhkan migrasi dan deteksi data usang.

## Decision

Gunakan sesi worker lokal di memori dan dialog AppKit dari panel aktif. Batasi mutasi pada profil lokal terkelola dengan direktori stabil yang dikendalikan pengguna. Gunakan operasi tunggal pada file biasa dan folder kosong. Tolak timpa dan hapus rekursif. Ini memperluas daftar operasi 0003 hanya melalui tinjauan baru.

## Rationale

Worker sudah memiliki pemeriksaan akun, hak dan transaksi reservasi. Satu operasi singkat bisa memegang transaksi penulis sampai efek selesai. Pencarian tidak memberi izin menulis.

## Feature design

Satu sesi aktif memiliki ID acak, akar fisik, profil beserta versi, nomor halaman berurutan, antrean folder dan peta unik path relatif ke jenis, perangkat, inode, mode, pemilik, ukuran, waktu modifikasi dan perubahan dengan nanodetik. Satu rencana opsional menyimpan operasi, sasaran, nama baru bila perlu dan token acak sekali pakai selama maksimal lima menit. Restart membuang keduanya.

Mulai → halaman parsial → lengkap sesudah pemeriksaan ulang atau parsial dengan alasan. Ganti sesi membatalkan token lama. Tolak halaman lompat atau berulang. Batasi ukuran balasan dan pekerjaan. Saat melewati batas tampilkan parsial.

| IPC panel v1 UID sama | Masukan wajib dan hasil | Sumber dan batas |
|---|---|---|
| Mulai dan lanjut | Folder aktif, rekursi lalu ID dan nomor halaman. Batal memakai ID | Worker membaca direktori lokal tanpa mengikuti tautan. Bandingkan profil fisik, revisi dan nama terlipat 006. Laporkan pengecualian meski filter aktif |
| Pilih | Baris terlihat atau semua hasil lengkap | Filter panel dari masukan opsional berupa bagian nama, glob, jenis, batas byte dan waktu modifikasi. Gabungkan path pilihan dan turunan yang ditemukan. Tampilkan total diketahui. Satu file valid dapat kembali ke tinjauan Salin 0002 |
| Detail | ID dan path terdaftar | Atribut dari stat, path relatif tanpa awalan privat, checksum dari pembacaan eksplisit file stabil memakai CommonCrypto |
| Tinjau | ID, operasi, path terdaftar atau nama anak baru | Ringkasan dari profil dan revisi worker. Satu item, ukuran logis file atau nol untuk folder kosong. Hapus permanen tanpa jaminan pemulihan |
| Setujui | Token, persetujuan, alias dan jumlah untuk produksi, izin hapus terpisah | Periksa ulang setiap fakta, hak OS dan profil. Tolak token usang dan jangan ulangi efek ambigu |

Buka komponen relatif tanpa symlink. Larang komponen keluar akar, nama ambigu, sasaran lintas volume dan akar sebagai objek. Periksa hak baca leluhur dan hak eksklusif objek serta slot lama dan baru di registri bersama dalam transaksi penulis 006. Pertahankan sampai operasi atomik selesai. Jika kendali direktori atau bukti tidak tersedia, sarankan tunggu dan tinjau ulang. Jangan simpan persetujuan atau jalankan konten.

## Build plan

- [x] Buktikan satu file nyata lewat halaman worker, atribut dan checksum. Uji folder kosong, symlink, konflik dan filter (AC-1, AC-3).
- [x] Sambungkan dialog, pilihan dan batal. Uji perubahan, halaman terputus, folder tertutup dan total unik lewat IPC serta panel (AC-1, AC-2).
- [x] Uji satu perubahan disetujui lalu penolakan akar, izin, produksi sintetis, revisi dan reservasi sesudah restart (AC-3, AC-4).

## Consequences

Pemeriksaan ulang memerlukan waktu sebanding dengan jumlah entri. Tidak ada migrasi. Untuk mundur hentikan worker dan pulihkan paket sebelumnya. Perubahan file yang sudah berhasil tidak dibatalkan.

## Follow-up

Kualifikasi layanan di 022, banyak tujuan di 029 dan dua instalasi mandiri di 035.
