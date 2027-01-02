# 0009. Hak per operasi untuk tujuh adapter

**Date**: 2027-01-02
**Status**: In Progress

## Summary

Pengembang dapat mencoba satu layanan di loopback dan memeriksa isi hasilnya. Produk tetap menolak aktivasi selama kualifikasi layanan belum lengkap.

## Context

[038](../../scope/038-bte-adapter-tambahan.md) memakai kontrak 0004, 0005 dan keputusan efek 0007. Volume terpasang tidak membuktikan SMB langsung. Site hanya memberi akses sumber.

## Requirements

* AC-1. Pisahkan daftar, baca, tulis, lanjut per arah, verifikasi dan bersih per layanan, akun, akar, revisi dan masa izin. Tolak produksi, nama ambigu dan hak yang belum diuji.
* AC-2. Buktikan WebDAV dan SMB lewat jaringan lokal termasuk konflik, putus, pemulihan dan bersih.
* AC-3. Uji matriks Drive, OneDrive, Dropbox, B2 dan Azure secara terpisah termasuk versi, nama, resume dan integritas.
* AC-4. Niat akhir tersimpan sebelum efek. Rekonsiliasi berulang tidak mengulang mutasi atau mengakui objek pesaing.

## Options considered

Satu adapter volume kehilangan identitas revisi. SDK di inti mengikat kontrak Blood pada host dan memperluas dependensi produk.

## Decision

Inti Blood menguji bukti per aksi. Adapter referensi Python di providers hanya mengakses loopback dengan identitas sintetis. Profil lokal memakai direktori datar privat eksklusif, satu penulis dan objek kecil. Tolak daftar terpotong, nama di luar subset portabel dan operasi yang belum dapat dibuktikan. Jangan menyambungkan adapter ke host produk.

## Rationale

HTTP dan SMB langsung dapat diuji tanpa mount. Emulator Azure menjalankan SDK riil. Fixture HTTP memeriksa kontrak empat layanan tanpa memberikan akses akun. Akar eksklusif diperlukan khususnya ketika nama dapat berulang atau menciptakan versi baru.

## Feature design

| Nilai | Asal |
|---|---|
| Hak dan waktu | Profil uji, bukti operasi dalam sesi dan jam host |
| Nama dan tujuan | Satu komponen ASCII dari pemanggil dalam akar beku |
| Revisi dan offset | Metadata layanan dan panjang prefiks yang dicocokkan ulang |
| Integritas | SHA256 sumber dibandingkan dengan baca balik penuh |
| Hasil akhir | Niat privat, tanda terima versi dan pengamatan ulang |

## Build plan

1. AC-1, AC-2. Buktikan file kecil WebDAV lalu SMB2. Uji penolakan profil dan nama sebelum jaringan.
2. AC-3. Tambah transport per layanan. Bandingkan daftar dan isi, ubah prefiks dan revisi, tolak lanjut yang tidak didukung.
3. AC-4. Putus setelah mutasi, buka jurnal lagi dua kali dan hitung pengiriman. Tanpa tanda terima yang cocok tahan hasil. Uji juga tabrakan dengan byte identik.

## Consequences

Tidak ada migrasi host. Hentikan adapter untuk mundur dan simpan jurnal yang belum pasti. Kualifikasi di 038 tetap wajib untuk autentikasi nyata, batas layanan, transport terlindung dan konkurensi layanan.

## References

[RFC 4918](https://www.rfc-editor.org/rfc/rfc4918), [SMB](https://github.com/jborean93/smbprotocol), [Drive](https://developers.google.com/workspace/drive/api/guides/manage-uploads), [Graph](https://learn.microsoft.com/en-us/graph/api/driveitem-createuploadsession), [Dropbox](https://developers.dropbox.com/en-us/error-handling-guide), [B2](https://www.backblaze.com/docs/cloud-storage-file-versions), [Blob](https://learn.microsoft.com/python/api/azure-storage-blob/azure.storage.blob.blobclient).
