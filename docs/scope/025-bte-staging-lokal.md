# 025 · Staging lokal

**Pemilik** bte · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena pembacaan dan unggahan dapat pulih pada waktu berbeda.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

BTE dapat memindahkan file antarremote lewat salinan privat penuh per file. Staging bukan bukti akhir. Copy server dan streaming ditunda ke P1.

**Tanggung jawab** Perluasan BTE-018 untuk dua lokasi remote. Pemilik ID di [007 Salin lokal](007-bte-salin-lokal.md).

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-005, BTE-006, BTE-010, BTE-011, BTE-013, BTE-014, BTE-015, BTE-018, BTE-019, BTE-020

**Konsumen** BTFS.

**Uji terkait** TF08, TF09, TF10, TF18

**Prasyarat** [015 Volume dan server file](015-bte-volume-dan-server-file.md), [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md), [020 Transfer GCS](020-bte-transfer-gcs.md). Adapter file, S3 serta GCS menyediakan dua sisi dengan bukti revisi dan posisi yang berbeda.

**Paralel dan hambatan** Aturan sumber dan integrasi desktop dapat maju sendiri. Tanpa izin, ruang atau ukuran yang dibatasi, staging tertahan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Biaya dan reservasi ruang staging | Pengiriman | planned |
| 2 | Dua tahap yang pulih terpisah | Pengiriman | planned |

## Pengiriman

### 1. Biaya dan reservasi ruang staging · planned · needs a decision

Perhitungkan file aktif bersamaan, sisa yang masih diperlukan, margin dan kemungkinan baca balik tanpa menghitung alokasi dua kali.

**Done when:** Rute menampilkan satu kali masuk per revisi yang boleh dibagi dan satu kali keluar per tujuan. Ruang diperiksa ulang per file. Ukuran tak diketahui tanpa batas yang disetujui dan dicadangkan menghentikan penerimaan.

- [ ] Rancang (spec): `/architect Biaya dan reservasi ruang staging`

### 2. Dua tahap yang pulih terpisah · planned · needs a decision

Validasi revisi, izin dan seluruh isi staging sebelum unggah. Pisahkan checkpoint baca dan tulis.

**Done when:** Putus unggah dan restart hanya memulihkan tahap kedua dari staging sah. Staging rusak atau perubahan sumber menahan pekerjaan. Pembersihan terbatas pada milik pekerjaan yang bebas dari kebutuhan pemulihan.

- [ ] Rancang (spec): `/architect Dua tahap yang pulih terpisah`
