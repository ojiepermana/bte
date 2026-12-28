# 038 · Adapter tambahan

**Pemilik** bte · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** planned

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
| 1 | WebDAV dan SMB langsung | Lanjutan | planned |
| 2 | Adapter penyimpanan cloud P1 | Lanjutan | planned |

## Lanjutan

### 1. WebDAV dan SMB langsung · planned · needs a decision

Pisahkan akses protokol langsung dari volume NAS terpasang. Periksa batas akar dan izin per akun.

**Done when:** Setiap layanan memiliki bukti daftar, baca, tulis, lanjut, konflik, verifikasi serta pembersihan sesuai kemampuan. Kegagalan saat koneksi putus tidak menyebabkan timpa tanpa izin.

- [ ] Rancang (spec): `/architect WebDAV dan SMB langsung`

### 2. Adapter penyimpanan cloud P1 · planned · needs a decision

Bedakan Google Drive, OneDrive, Dropbox, Backblaze B2 dan Azure Blob menurut izin, versi dan cara memulihkan transfer.

**Done when:** Setiap layanan memiliki hasil matriks sendiri untuk daftar, baca, tulis, resume, checksum, batas nama dan rekonsiliasi. Hanya operasi dan arah yang lulus tersedia. Hak baca Site tidak memberi hak tulis.

- [ ] Rancang (spec): `/architect Adapter penyimpanan cloud P1`
