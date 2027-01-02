# 020 · Transfer GCS

**Pemilik** bte · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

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
| 1 | Generasi dan unggahan GCS | Akses | in-progress |

## Akses

### 1. Generasi dan unggahan GCS · in-progress

Uji jalur JSON API, akun resmi, bucket, prefix, isi, metadata dan pembatasan pembuatan objek baru.

**Done when:** Generasi basi atau nama yang sudah terisi menahan mutasi bersyarat. URI sesi terlindungi. Setelah restart, unggahan memakai offset persisten dari server. Baca, daftar dan tulis dibuktikan dengan generasi serta CRC32C yang sesuai.

- [x] Rancang (spec): `/architect Generasi dan unggahan GCS` · [0010](../specs/bte/0010-transfer-gcs.md)
- [ ] /develop Generasi dan unggahan GCS
- [ ] /check verify
- [ ] /check review
- [ ] /test
- [ ] /document

## Pengembangan lokal dan kualifikasi akhir

Tahap lokal meliputi implementasi, integrasi HTTP privat dengan data sintetis, regresi, review independen dan pengujian ulang. [Laporan lokal](020-bte-transfer-gcs/final-report.md) menjadi dasar pengembangan hilir setelah lulus. Fitur tetap terbuka, 0/1, tanpa aktivasi produksi.

Untuk setiap uji eksternal gunakan akun uji resmi terisolasi, bucket uji berversi dan prefiks unik, izin minimum sesuai operasi, serta persetujuan biaya terpisah. Jangan gunakan akun pribadi. Simpan hanya bukti tersanitasi.

| AC | Bukti lokal | Kualifikasi GCS yang masih diperlukan |
|---|---|---|
| AC-1 | Halaman, metadata, baca bersyarat, CRC dan konflik lokal | Dengan izin daftar dan baca, ulangi pada beberapa halaman nyata. Cocokkan nama, generasi, ukuran, CRC dan isi unduhan dengan sampel |
| AC-2 | Nama terisi, generasi basi dan balapan | Dengan dua penulis uji, buat objek baru dan ubah metadata bersyarat. Sisipkan pesaing setelah sesi dimulai dan menjelang akhir. Periksa penolakan serta riwayat versi tanpa timpa |
| AC-3 | Putus proses, posisi server dan batas ukuran | Dengan izin unggah, putus sebelum ACK dan mulai ulang. Bandingkan Range server, posisi data pertama dan CRC akhir pada sesi resmi |
| AC-4 | Balasan hilang dan adopsi berulang | Dengan izin baca versi, putus balasan akhir dan pulihkan dua kali. Hitung satu versi milik operasi dan satu hasil lokal |
| AC-5 | Veto, jeda, penyimpanan privat dan paket terpisah | Dengan identitas uji resmi, cabut akses dan uji token kedaluwarsa serta pembaruan pada akun yang tepat. Pastikan tidak ada mutasi tanpa izin atau rahasia pada diagnostik |
