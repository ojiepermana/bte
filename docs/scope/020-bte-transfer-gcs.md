# 020 · Transfer GCS

**Pemilik** bte · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena bukti versi dan posisi lanjutan berbeda dari S3.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

BTFS dapat membaca dan menulis GCS pada P0. Paket BDSM tetap dapat dibangun tanpa adapter ini sampai aktivasi tujuan P1.

**ID utama** BTE-020

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-006, BTE-010, BTE-012, BTE-013, BTE-014, BTE-015, BTE-018, BTE-019

**Konsumen** BTFS pada P0 dan BDSM pada P1.

**Uji terkait** TF06, TF09, TF10

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md), [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md). Gunakan bukti isi, kendali serta kategori hasil rekonsiliasi BTE. GCS tidak mewarisi asumsi multipart S3.

**Paralel dan hambatan** Profil tujuan BDSM dapat berjalan terpisah. Generasi berubah, akses hilang atau offset ambigu menahan lanjut.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Generasi dan unggahan GCS | Akses | planned |

## Akses

### 1. Generasi dan unggahan GCS · planned · needs a decision

Uji jalur JSON API, akun resmi, bucket, prefix, isi, metadata dan pembatasan pembuatan objek baru.

**Done when:** Generasi basi atau nama yang sudah terisi menahan mutasi bersyarat. URI sesi terlindungi. Setelah restart, unggahan memakai offset persisten dari server. Baca, daftar dan tulis dibuktikan dengan generasi serta CRC32C yang sesuai.

- [ ] Rancang (spec): `/architect Generasi dan unggahan GCS`
