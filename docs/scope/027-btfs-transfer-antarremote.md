# 027 · Transfer antarremote

**Pemilik** btfs · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena biaya, kapasitas dan status dua tahap harus terlihat bersamaan.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna melihat dampak nyata sebelum menyalin dari satu remote ke remote lain. Laptop dan worker lokal tetap aktif. Metode tanpa staging penuh menunggu P1.

**ID utama** BTFS-009

**Kontrak BTE yang dipakai** BTE-004, BTE-005, BTE-006, BTE-010, BTE-013, BTE-014, BTE-018, BTE-020

**Uji terkait** TF08, TF09, TF10, TF18

**Prasyarat** [022 Lokasi dan objek](022-btfs-lokasi-dan-objek.md), [025 Staging lokal](025-bte-staging-lokal.md). Lokasi yang telah diuji memberi izin nyata. BTE menghitung kapasitas dan memulihkan tiap tahap.

**Paralel dan hambatan** Pengiriman manual BDSM dapat berjalan paralel. Penolakan staging atau ruang tidak cukup menahan transfer.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Simulasi SFTP menuju GCS | Pengiriman | planned |
| 2 | Pemulihan unggahan dari staging | Pengiriman | planned |

## Pengiriman

### 1. Simulasi SFTP menuju GCS · planned

Tampilkan eksekutor, masuk, keluar, ruang puncak, margin, egress, permintaan API, baca ulang dan biaya tambahan yang belum diketahui.

**Done when:** Untuk 12 file 100 GB dengan file terbesar 18 GB, satu staging dan margin usulan 2 GB, kebutuhan minimal 20 GB serta lalu lintas dasar 200 GB terlihat. Ruang bebas 15 GB menahan pekerjaan tanpa menulis.

- [ ] Kembangkan: `/develop Simulasi SFTP menuju GCS`

### 2. Pemulihan unggahan dari staging · planned

Beri alasan dan tindakan saat ruang rendah, sumber berganti atau tahap unggah putus.

**Done when:** Setelah ruang cukup, putus dan restart hanya melanjutkan unggahan dari offset server yang sah tanpa pembacaan sumber baru. Staging rusak ditahan. File yang masih diperlukan untuk pemulihan dipertahankan dan ruang yang terpakai terlihat.

- [ ] Kembangkan: `/develop Pemulihan unggahan dari staging`
