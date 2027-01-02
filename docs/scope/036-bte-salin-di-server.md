# 036 · Salin di server

**Pemilik** bte · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena tiap penyedia memiliki syarat salin dan bukti akhir sendiri.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Konsumen dapat meminta salin di server pada pasangan yang terbukti kompatibel. Aktivasi antarmuka BTFS menyusul. Staging tetap jalur P0.

**ID utama** BTE-021

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-006, BTE-012, BTE-013, BTE-014, BTE-018, BTE-020

**Konsumen** BTFS.

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md), [020 Transfer GCS](020-bte-transfer-gcs.md). Bukti objek, generasi dan rekonsiliasi membatasi kombinasi S3 atau GCS yang dapat ditawarkan.

**Paralel dan hambatan** Streaming dapat diteliti terpisah. Tanpa prasyarat revisi dan nama, metode tidak tersedia.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Salinan di ruang provider | Lanjutan | in-progress |

## Lanjutan

### 1. Salinan di ruang provider · in-progress

Uji salinan dalam S3 atau rewrite GCS per kombinasi izin, versi, syarat tulis dan kemampuan asinkron. Ekstensi SFTP hanya bila terbukti.

**Done when:** Isi tidak melewati laptop kecuali baca balik yang disetujui. Hasil terikat revisi dan bukti akhir. Setelah putus, status diperiksa sebelum retry. Perpindahan ke jalur lokal memerlukan izin baru.

- [x] Rancang [salin di server](../specs/bte/0014-salin-server.md).
- [ ] Kualifikasi akhir AC5 dengan layanan nyata. Produksi tetap tertutup.
