# 029 · Transfer per file

**Pemilik** btfs · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena keputusan harus benar per file, per tujuan dan per revisi.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna bisa mengirim pilihan file dan folder ke beberapa lokasi serta memilih mode aman. Tidak ada transaksi atomik satu folder atau pembersihan rekursif karena sukses sebagian.

**ID utama** BTFS-007, BTFS-011

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-004, BTE-005, BTE-006, BTE-007, BTE-012, BTE-013, BTE-014, BTE-015, BTE-016, BTE-017, BTE-018, BTE-020

**Uji terkait** TF07, TF10, TF11, TF13, TF18

**Prasyarat** [022 Lokasi dan objek](022-btfs-lokasi-dan-objek.md), [023 Keputusan sumber](023-bte-keputusan-sumber.md). Kualifikasi lokasi dan keputusan sumber BTE memberi batas operasi sesuai izin dan bukti.

**Paralel dan hambatan** Staging BTFS dapat maju bersamaan. Perubahan sumber, bukti ambigu atau reservasi aktif menahan mutasi terkait.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Transfer pilihan dan hasil parsial BTFS | Pengiriman | in-progress |
| 2 | Pemeriksaan hasil dan sumber BTFS | Pengiriman | in-progress |

## Pengiriman

### 1. Transfer pilihan dan hasil parsial BTFS · in-progress

Bekukan inventaris yang disetujui, tujuan unik dan nama per file. Periksa kembali izin serta kapasitas saat eksekusi.

**Done when:** Pada dua tujuan, jumlah dan byte sesuai inventaris unik. Revisi berubah tertahan. SFTP sukses dan S3 putus pada 72% memberi 1 dari 2. Setelah restart hanya S3 dilanjutkan dan sumber tetap ada sampai semua syarat terpenuhi.

- [ ] Kembangkan: `/develop Transfer pilihan dan hasil parsial BTFS`

### 2. Pemeriksaan hasil dan sumber BTFS · in-progress

Tawarkan Periksa hasil sebelum retry. Bedakan Salin bawaan, Pindahkan dan retensi dari hapus manual.

**Done when:** Respons akhir hilang pada AWS, MinIO dan R2 tidak menggandakan objek. Generasi GCS basi tertahan. Tanpa kontrol eksklusif hanya Salin tersedia. Reservasi aktif menahan pindah, timpa, hapus dan rename. Batal retensi menyimpan file dan ulangi hapus tidak mengirim ulang.

- [ ] Kembangkan: `/develop Pemeriksaan hasil dan sumber BTFS`

## Gerbang lokal

[Rancangan 0006](../specs/btfs/0006-transfer-per-file.md) dan [bukti lokal](029-btfs-transfer-per-file/test-report.md). Kedua fitur menunggu kualifikasi endpoint dan perangkat. Produksi tetap nonaktif.
