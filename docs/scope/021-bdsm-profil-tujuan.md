# 021 · Profil tujuan

**Pemilik** bdsm · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena kemampuan tiap tujuan harus terbukti terpisah.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat memilih lokasi pengiriman yang sesuai dan memahami hasil uji serta riwayatnya. GCS dan Dropbox sebagai tujuan menunggu P1.

**ID utama** BDSM-010

**Kontrak BTE yang dipakai** BTE-003, BTE-006, BTE-012, BTE-013, BTE-014, BTE-018, BTE-019

**Uji terkait** B03, B04, AT08, AT10, AT16

**Prasyarat** [010 Unduhan pertama](010-bdsm-unduhan-pertama.md), [015 Volume dan server file](015-bte-volume-dan-server-file.md), [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md). File final, adapter volume dan server, serta multipart memberi dasar uji seluruh profil P0.

**Paralel dan hambatan** Kualifikasi GCS BTFS dapat berjalan sendiri. Identitas atau izin berubah menahan penggunaan hasil uji lama.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Tujuan berversi dan riwayat BDSM | Pengiriman | planned |
| 2 | Kualifikasi tujuan BDSM | Pengiriman | planned |

## Pengiriman

### 1. Tujuan berversi dan riwayat BDSM · planned · needs a decision

Simpan alias unik, versi, akun, akar, batas koneksi, laju dan konflik untuk folder, disk, NAS terpasang, FTP, FTPS, SFTP, AWS S3 serta endpoint kompatibel.

**Done when:** Daftar, baca, tulis, lanjut, verifikasi dan pembersihan punya hasil bertanggal sendiri. Uji tulis memerlukan izin dengan nama unik. Sisa uji serta riwayat terlihat. Volume salah, sertifikat tidak sah atau perubahan host key menahan operasi.

- [ ] Rancang (spec): `/architect Tujuan berversi dan riwayat BDSM`

### 2. Kualifikasi tujuan BDSM · planned

Pastikan paket menawarkan hanya operasi yang terbukti dan mengungkap biaya baca balik.

**Done when:** FTP memerlukan persetujuan, FTPS tidak turun ke FTP dan SFTP memeriksa host. AWS dan satu endpoint lain memenuhi B04. MinIO masih usulan. Klaim R2 menunggu bukti paket tersendiri.

- [ ] Kembangkan: `/develop Kualifikasi tujuan BDSM`
