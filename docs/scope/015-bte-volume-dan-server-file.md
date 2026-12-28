# 015 · Volume dan server file

**Pemilik** bte · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena sifat volume dan kemampuan tiap protokol berbeda.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Host dapat memilih transfer langsung antara lokasi lokal dan volume atau server file. NAS terpasang dan SMB langsung memiliki prioritas terpisah. SMB langsung menunggu P1.

**Tanggung jawab** Perluasan BTE-018 untuk volume dan protokol file. Pemilik ID di [007 Salin lokal](007-bte-salin-lokal.md).

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-006, BTE-010, BTE-012, BTE-014, BTE-015, BTE-017, BTE-018, BTE-019

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** B03, AT08, AT13, TF06

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md). Alur salin lokal memberi bukti isi. Kendali BTE menyediakan pembatalan, batas laju dan pemulihan.

**Paralel dan hambatan** Multipart S3 dapat disiapkan bersamaan. Identitas volume, host atau bukti revisi yang hilang menahan operasi.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Volume eksternal dan NAS terpasang | Akses | planned |
| 2 | Transfer FTP dan FTPS | Akses | planned |
| 3 | Transfer SFTP terverifikasi | Akses | planned |

## Akses

### 1. Volume eksternal dan NAS terpasang · planned

Bedakan folder biasa dari volume yang memiliki identitas, hak dan jaminan penguncian tersendiri.

**Done when:** Baca, daftar, tulis, pemeriksaan hasil dan putus sambung terbukti pada tiap profil. Volume lepas atau berubah tidak membuat folder pengganti. Identitas file dan induk diperiksa sebelum mutasi.

- [ ] Kembangkan: `/develop Volume eksternal dan NAS terpasang`

### 2. Transfer FTP dan FTPS · planned · needs a decision

Laporkan kemampuan baca dan tulis terpisah untuk mode biner. FTP membutuhkan peringatan dan izin per profil.

**Done when:** FTPS melindungi kanal kontrol dan data dengan pemeriksaan rantai serta nama host, tanpa turun ke FTP. B03 membuktikan paralelisme, batal, restart baca serta tulis sesuai kemampuan dan file di atas 4 GB tanpa callback tertinggal.

- [ ] Rancang (spec): `/architect Transfer FTP dan FTPS`

### 3. Transfer SFTP terverifikasi · planned · needs a decision

Pertahankan identitas host dan sumber, termasuk saat endpoint tidak menyediakan versi.

**Done when:** Perubahan host key memblokir akses. Prefiks saja tidak membuktikan revisi. Tanpa bukti kuat, tahan lanjut atau minta salinan baru. B03 mencakup file di atas 4 GB, daftar, baca, tulis, putus sambung dan batal paralel tanpa callback menggantung.

- [ ] Rancang (spec): `/architect Transfer SFTP terverifikasi`
