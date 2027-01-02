# 0006. Bukti akses volume dan server file

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Worker dapat memilih satu lokasi yang sudah diuji untuk menerima atau mengirim berkas. Bila identitas berubah, pekerjaan menunggu pemeriksaan tanpa membuat tujuan pengganti.

## Context

BTE 0004 mengandalkan pohon lokal terkendali. Volume dapat lepas, server dapat memakai nama lama untuk isi baru dan dukungan melanjutkan unduhan belum tentu berlaku untuk unggahan. Scope 015 memperluas BTE-018 pada macOS Apple Silicon.

## Requirements

* AC-1. Uji daftar, baca, tulis, baca balik, putus dan sambung per disk eksternal dan NAS terpasang. Uji lanjut kedua arah pada disk. Pindah induk, ganti berkas, ganti volume dan lepas volume harus menghentikan mutasi tanpa membuat folder.
* AC-2. FTP biasa hanya sesudah peringatan dan persetujuan untuk versi profil itu di luar produksi. Uji daftar serta aliran biner dua arah. Catat dukungan restart baca dan tulis secara independen.
* AC-3. FTPS eksplisit mewajibkan TLS pada kontrol dan data. Tolak rantai asing, nama salah, penolakan proteksi data dan layanan polos tanpa mengulang dengan FTP.
* AC-4. SFTP memeriksa kunci host sebelum autentikasi pada setiap koneksi. Uji daftar, baca, tulis, putus dan sambung. Tahan kunci berubah, bukti hilang dan isi berubah sesudah prefiks yang sama.
* AC-5. Untuk setiap protokol server, buktikan transfer nyata melebihi 4 GiB, offset 64 bit, paralelisme dan pembatalan satu pekerjaan tanpa mengganggu pekerjaan lain. Sesudah selesai tidak ada callback tersisa. Uji restart yang didukung dan penolakan yang aman untuk arah lain.

## Options considered

Program baris perintah memudahkan percobaan tetapi menyulitkan pelacakan callback dan kuota. Satu build libcurl dengan dukungan SSH menyatukan kendali tetapi membutuhkan distribusi khusus. Adapter native terpisah bisa memakai libcurl sistem untuk FTP dan FTPS, dengan biaya memelihara backend SSH.

## Decision

Gunakan adapter native di luar inti Blood. Pilih libcurl multi untuk FTP dan FTPS serta libssh2 untuk SFTP, melalui libcurl 8.14.1 atau lebih baru dengan backend libssh2 dan pemeriksaan kunci SHA256. Pertahankan kontrak bukti yang sama untuk volume. **Implementation skills**: tidak ada tambahan.

## Rationale

Build sistem yang diperiksa tidak menawarkan SFTP. Pemisahan menjaga pemeriksaan inti luring dan memberi pemilik worker cara menutup satu operasi tanpa menutup pekerjaan lain.

## Feature design

| Data | Identitas dan hubungan | Nilai wajib |
|---|---|---|
| Profil | ID dan revisi beku dari host, satu ke banyak uji | Jenis, akar, hak, lingkungan, identitas mount atau host dan port. Khusus FTP ada bukti peringatan dan izin. Khusus SFTP ada kunci tepercaya dari host |
| Uji | Satu hasil per operasi, profil, build dan waktu UTC | Diizinkan, ditolak atau belum diketahui. Nama sisa opsional bila pembersihan gagal |
| Percobaan | ID pekerjaan dan generasi 0005, satu pemilik | Arah, nama beku, ukuran dan batas byte u64, referensi sumber dan bagian milik sendiri, hasil dan alasan. Bukti isi opsional sampai diperiksa |

Host menyimpan referensi di jurnal privat yang sudah ada. Tidak ada migrasi produk. Rahasia dipinjam hanya selama operasi. Jangan mencatat jalur privat, URL berisi akun, kunci atau muatan. Gunakan akar terkendali per profil dan satu komponen nama sah per operasi. Tolak traversal, tautan, karakter kontrol dan peralihan endpoint.

| Operasi adapter | Masukan dan sumber nilai | Keluaran dan batas |
|---|---|---|
| Buka dan daftar | Profil beku, hak daftar, identitas saat membuka dari sistem berkas atau sesi terautentikasi | Alirkan nama secara terbatas. Kesalahan parsial tidak membuktikan ketiadaan |
| Baca dan tulis | Hak per arah, deskriptor lokal, nama, offset, anggaran dan token batal dari worker | Hitung byte aktual per arah. Uji tulis dengan izin khusus dan nama unik. Tanpa kendali eksklusif atas bagian, tahan tulis |
| Lanjut | Batas persisten dan pemilik dari jurnal, kemampuan teruji untuk arah itu, bukti revisi dan isi prefiks | Cocokkan panjang dan isi bagian dengan rentang sumber beku. Tolak selisih, pemilik lama dan kemampuan tak diketahui |
| Periksa | Izin biaya, ukuran dan isi snapshot, hasil baca penuh independen | Bandingkan seluruh byte atau SHA256 serta panjang. Laporkan bukti sesi, hasil belum terverifikasi atau isolasi |
| Hentikan | Veto persisten dan pembatalan dari 0005 | Hentikan I/O, lepas handle, tunggu callback habis sebelum mengembalikan kendali. Efek ambigu menunggu rekonsiliasi |

Host memeriksa versi, backend, protokol dan dukungan offset besar dari pustaka yang dimuat. Berlakukan bukti hanya untuk sesi, revisi profil, mount, identitas server dan build yang sama. Gunakan batas koneksi 15 detik, tanpa kemajuan 60 detik dan blok paling besar 1 MiB. Host boleh memperketatnya. Catat offset aktual di atas 4 GiB pada kedua arah, termasuk posisi aliran bila restart tidak tersedia.

Untuk volume, ikat jenis mount, identitas volume, induk dan objek melalui deskriptor serta pemeriksaan ulang jalur sebelum tiap mutasi. Periksa hak dan jaminan penguncian profil. Jurnal tetap di disk privat lokal. Wajib ada penguasaan pohon oleh host selama mutasi, termasuk larangan pemindahan induk di antara pemeriksaan dan tulis. Kunci proses lokal saja tidak cukup untuk NAS. Jangan membuat akar. Setelah pemasangan ulang, periksa ulang identitas dan hak sebelum melanjutkan. Tolak perubahan meski nama sama.

Untuk server, batasi koneksi dan waktu tanpa kemajuan. Pakai penyimpanan kepercayaan host atau CA uji khusus. Jangan terima kunci pertama secara otomatis. Ukur restart melalui operasi biner dengan isi pembanding. Tanpa versi remote, baca ulang sumber lengkap terhadap snapshot sebelum dipakai. Bila isi berubah saat pembacaan ulang atau stabilitas tidak dapat dijamin, tahan penggunaan snapshot. Bukti tujuan membutuhkan baca balik stabil dalam sesi. Tanpa bukti kuat yang masih berlaku, tahan lanjut. Salinan baru memerlukan persetujuan dan nama terpisah.

Alur normal bergerak dari siap ke aktif, kemudian pemeriksaan dan hasil. Gunakan blok terbatas dan izin giliran 0005. Setelah putus, tahan sampai sesi lama berakhir dan bukti diperiksa ulang. Host menangani reservasi dan niat publikasi menurut 0003 dan 0004. Keberhasilan pengiriman bagian tidak mengizinkan timpa, hapus atau publikasi ulang.

## Build plan

1. AC-1. Buktikan satu berkas dari disk ke tujuan dan kembali. Ulangi pada NAS, termasuk kegagalan identitas dan hak.
2. AC-2, AC-3. Jalankan layanan FTP dan FTPS terisolasi. Bandingkan byte biner, uji izin dan kegagalan TLS, lalu potong aliran di kedua arah.
3. AC-4. Sambungkan SFTP ke server uji, ganti kunci, ubah ekor dan ulangi setelah putus.
4. AC-5. Jalankan transfer besar dan pembatalan bersamaan per layanan. Periksa jumlah byte, isi, waktu selesai dan jumlah callback hidup. Jalankan regresi inti serta workspace.

## Consequences

Baca ulang menambah lalu lintas. Pemilik paket memeriksa backend dan kemampuan build sebelum aktivasi. Untuk mundur, hentikan giliran baru, tunggu penutupan, pertahankan bagian dan jurnal lalu nonaktifkan profil terkait.

## Follow-up

Pisahkan hasil disk virtual, direktori biasa dan layanan loopback dari hasil perangkat dan layanan uji eksternal. Integrasi aplikasi ada di 021 dan 022. SMB langsung menunggu P1.
