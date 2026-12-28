# 016 · Site dan akun

**Pemilik** bdsm · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena identitas akun dan file harus bertahan saat akses diperbarui.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat memilih file dari akun Site yang sah dan memulihkan unduhan. Dropbox adalah sasaran P0 untuk sumber. Hak tulis ke Dropbox menunggu P1.

**ID utama** BDSM-008

**Kontrak BTE yang dipakai** BTE-002, BTE-017, BTE-019

**Uji terkait** AT04, AT05, AT06, AT18

**Prasyarat** [013 Segmen dan pemulihan](013-bdsm-segmen-dan-pemulihan.md). Validasi HTTP membatasi pemakaian tautan dan rentang baru saat sesi berakhir.

**Paralel dan hambatan** Adapter tujuan dapat maju paralel. Ketiadaan izin resmi atau ketidakcocokan identitas menahan file terdampak.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Site Manager multiakun | Akses | planned |
| 2 | Pemulihan Dropbox pada 78 GB | Akses | planned |

## Akses

### 1. Site Manager multiakun · planned · needs a decision

Bedakan domain, integrasi resmi, ikon dan akun. Pilih satu atau banyak file Dropbox melalui akses resmi, browser sistem dan OAuth dengan PKCE.

**Done when:** Dua akun satu domain tetap terpisah. Sepuluh pekerjaan pada satu akun meminta satu autentikasi ulang dengan validasi tiap file. Putus akun membersihkan akses, menawarkan pencabutan, mempertahankan file dan menunggu akun yang sama.

- [ ] Rancang (spec): `/architect Site Manager multiakun`

### 2. Pemulihan Dropbox pada 78 GB · planned

Tautan kedaluwarsa boleh diperbarui dalam izin semula. Periksa ID, revisi, representasi dan rentang setiap file.

**Done when:** Pada 78 GB persisten dari 100 GB, hanya 22 GB diambil bila akun, revisi dan rentang sah. Hash Dropbox cocok. Perubahan revisi walau nama dan ukuran sama mempertahankan parsial tanpa transfer. AT04 lengkap juga memerlukan aturan berizin.

- [ ] Kembangkan: `/develop Pemulihan Dropbox pada 78 GB`
