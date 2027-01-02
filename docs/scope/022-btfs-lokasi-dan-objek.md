# 022 · Lokasi dan objek

**Pemilik** btfs · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena daftar dan transfer dua arah perlu dibuktikan per lokasi.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna bisa membuka dua akun remote dan menjelajah objek. Jalur langsung P0 memakai satu sisi lokal. Transfer dua remote melalui staging menyusul.

**ID utama** BTFS-006, BTFS-013

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-006, BTE-010, BTE-012, BTE-013, BTE-014, BTE-017, BTE-018, BTE-020

**Uji terkait** B03, B04, TF02, TF03, TF04, TF05, TF06, TF10, TF15

**Prasyarat** [014 Izin dan koneksi](014-btfs-izin-dan-koneksi.md), [015 Volume dan server file](015-bte-volume-dan-server-file.md), [017 Inventaris dan operasi file](017-btfs-inventaris-dan-operasi-file.md), [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md), [020 Transfer GCS](020-bte-transfer-gcs.md). Hak akses, inventaris, adapter volume dan server, S3 dan GCS memungkinkan kualifikasi per lokasi.

**Paralel dan hambatan** Pengiriman BDSM dapat berkembang sendiri. Operasi tanpa bukti kemampuan tetap nonaktif.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Kualifikasi dua arah BTFS | Pengiriman | in-progress |
| 2 | Bucket, prefix dan versi objek | Pengiriman | in-progress |

## Pengiriman

### 1. Kualifikasi dua arah BTFS · in-progress

Uji lokal, disk eksternal, NAS terpasang, FTP, FTPS, SFTP, AWS, MinIO, R2 dan GCS secara terpisah. Periksa juga dua akun remote pada panel yang dapat ditukar.

**Done when:** TF02 dan TF06 membuktikan pemulihan tab tanpa transfer, daftar, baca, tulis, pembatalan, putus sambung dan isi cocok dua arah di atas 4 GB. B03 menguji integrasi transfer. B04 meliputi AWS, MinIO dan R2. Generasi GCS basi ditahan.

- [ ] Kembangkan: `/develop Kualifikasi dua arah BTFS`

### 2. Bucket, prefix dan versi objek · in-progress

Tampilkan metadata, ukuran, tipe, waktu, checksum, kelas serta versi sesuai hak. Bedakan objek nol byte dari direktori.

**Done when:** Paginasi tidak melewatkan key. Benturan pemetaan meminta pilihan. Rename tanpa dukungan hanya menawarkan Salin ke key baru. Dampak hapus yang tak diketahui menahan tindakan. Hanya sesi multipart BTFS yang boleh dibersihkan.

- [x] Rancang (spec): `/architect Bucket, prefix dan versi objek`

## Gerbang lokal

[Rancangan 0005](../specs/btfs/0005-lokasi-dan-objek.md) mengikat kedua fitur. [Hasil pengujian](022-btfs-lokasi-dan-objek/test-report.md) dan [serah terima](022-btfs-lokasi-dan-objek/final-report.md) memisahkan hasil host kualifikasi dari layanan. Kedua fitur tetap terbuka sampai pengujian endpoint dan perangkat selesai. Jangan aktifkan produksi.
