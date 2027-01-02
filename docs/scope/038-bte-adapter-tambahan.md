# 038 · Adapter tambahan

**Pemilik** bte · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena tujuh layanan perlu dikualifikasi secara terpisah.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang dapat mengaktifkan adapter P1 secara selektif. Daftar layanan yang muncul tetap keputusan setiap produk.

**ID utama** BTE-023

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-006, BTE-010, BTE-012, BTE-013, BTE-014, BTE-018, BTE-019

**Konsumen** BTFS dan BDSM sesuai layanan dan prioritas produk.

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md), [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md). Kontrak lokal, kendali dan pemulihan efek eksternal menyediakan kriteria uji lintas layanan.

**Paralel dan hambatan** Setiap layanan dapat dibuktikan terpisah. Izin atau kemampuan yang belum pasti menonaktifkan operasi terkait saja.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | WebDAV dan SMB langsung | Lanjutan | in-progress |
| 2 | Adapter penyimpanan cloud P1 | Lanjutan | in-progress |

## Lanjutan

### 1. WebDAV dan SMB langsung · in-progress

Pisahkan akses protokol langsung dari volume NAS terpasang. Periksa batas akar dan izin per akun.

**Done when:** Setiap layanan memiliki bukti daftar, baca, tulis, lanjut, konflik, verifikasi serta pembersihan sesuai kemampuan. Kegagalan saat koneksi putus tidak menyebabkan timpa tanpa izin.

- [ ] Rancang (spec): `/architect WebDAV dan SMB langsung`

### 2. Adapter penyimpanan cloud P1 · in-progress

Bedakan Google Drive, OneDrive, Dropbox, Backblaze B2 dan Azure Blob menurut izin, versi dan cara memulihkan transfer.

**Done when:** Setiap layanan memiliki hasil matriks sendiri untuk daftar, baca, tulis, resume, checksum, batas nama dan rekonsiliasi. Hanya operasi dan arah yang lulus tersedia. Hak baca Site tidak memberi hak tulis.

- [ ] Rancang (spec): `/architect Adapter penyimpanan cloud P1`

## Kualifikasi akhir

[Rancangan dan AC](../specs/bte/0009-adapter-p1.md). Gate lokal mencakup tujuh jalur sintetis, review dan regresi. Lihat [laporan](038-bte-adapter-tambahan/final-report.md) untuk status. Kedua fitur tetap terbuka dan produksi mati.

| AC | Prasyarat eksternal | Cara dan batas bukti |
|---|---|---|
| 1 | Dua akun uji berizin berbeda per layanan | Uji tiap arah, cabut hak, ganti akar dan akun, pastikan profil Site tidak bisa menulis. Izin sintetis belum menguji IAM. |
| 2 | Server WebDAV TLS dan share SMB terlindung di perangkat terpisah | Daftar, baca, tulis, putus tiap arah, lanjut bila didukung, verifikasi isi, tabrak nama, bersihkan hanya milik sendiri. Uji alias, tautan dan ACL nyata. |
| 3 | Tenant uji Drive, OneDrive, Dropbox, bucket B2 dan kontainer Azure yang disetujui | Ulangi matriks per akun. Catat versi, checksum, nama batas, kuota, halaman, sesi kedaluwarsa dan byte lanjutan per arah. Fixture dan Azurite belum membuktikan layanan. |
| 4 | Dua penulis independen di setiap layanan | Hilangkan balasan akhir, mulai ulang dua kali dan hitung versi serta efek. Buktikan kondisi atomik atau ruang eksklusif sebelum mengizinkan tulis. |
