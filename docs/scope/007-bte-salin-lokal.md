# 007 · Salin lokal

**Pemilik** bte · **Fase** Alur lokal · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena satu salinan harus tetap benar ketika proses dihentikan.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang dapat menyalin file lokal tanpa UI dan memeriksa hasilnya. Cakupan awal BTE-018 memakai satu sisi lokal. Bukti volume, protokol dan staging bertambah pada scope BTE berikutnya.

**ID utama** BTE-014, BTE-018

**Kontrak BTE terkait** BTE-001, BTE-002, BTE-003, BTE-004, BTE-005, BTE-006, BTE-008, BTE-009, BTE-010, BTE-012, BTE-017, BTE-019

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** AT08, AT12, TF06

**Prasyarat** [006 Reservasi dan konflik](006-bte-reservasi-dan-konflik.md). Reservasi dan nama tetap melindungi publikasi saat proses pulih.

**Paralel dan hambatan** Kedua worker bisa disiapkan bersamaan. Kekurangan ruang atau revisi berubah menghentikan salinan terkait.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Salinan lokal yang dapat dipulihkan | Alur lokal | planned |
| 2 | Bukti integritas per versi akhir | Alur lokal | planned |

## Alur lokal

### 1. Salinan lokal yang dapat dipulihkan · planned · needs a decision

Selesaikan satu rencana nyata dari file lokal sampai hasil akhir menggunakan buffer terbatas dan host tanpa UI.

**Done when:** Daftar, baca dan tulis lokal bekerja tanpa internet. Setelah interupsi, hanya rentang sah yang dipakai kembali. Niat publikasi diperiksa sebelum mengulang. Hasil cocok dengan pembanding independen dan sumber tetap ada.

- [ ] Rancang (spec): `/architect Salinan lokal yang dapat dipulihkan`

### 2. Bukti integritas per versi akhir · planned · needs a decision

Pisahkan kelengkapan transport dari bukti isi, termasuk kemungkinan baca balik yang disetujui.

**Done when:** Bukti mencatat metode, algoritme, cakupan, pembanding, versi, waktu dan hasil. Satu byte berbeda mengisolasi hasil. Ukuran atau ETag multipart saja memberi status Terkirim · Belum terverifikasi dan menahan penghapusan.

- [ ] Rancang (spec): `/architect Bukti integritas per versi akhir`
