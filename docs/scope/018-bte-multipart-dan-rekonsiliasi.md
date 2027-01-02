# 018 · Multipart dan rekonsiliasi

**Pemilik** bte · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena respons akhir bisa hilang setelah objek terbit.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Konsumen dapat mengunggah dan memulihkan objek S3 tanpa membuat versi tambahan. Kemampuan Amazon S3, MinIO dan R2 dibuktikan terpisah. Aktivasi setiap paket menyusul.

**ID utama** BTE-013

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-005, BTE-006, BTE-010, BTE-012, BTE-014, BTE-015, BTE-018, BTE-019

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** B04, AT10, TF06, TF10

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md). Bukti lokal dan kendali pembatalan membatasi retry sebelum dan sesudah finalisasi.

**Paralel dan hambatan** Adapter file dapat maju bersamaan. Ketidakpastian efek memblokir percobaan baru dan pembersihan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Bagian unggahan S3 per endpoint | Akses | in-progress |
| 2 | Rekonsiliasi setelah respons akhir hilang | Akses | in-progress |

## Akses

### 1. Bagian unggahan S3 per endpoint · in-progress

Kenali region, endpoint, gaya alamat, kondisi tulis, versi, izin dan checksum. Lindungi ID sesi serta bukti setiap bagian.

**Done when:** Daftar dan baca menuju lokal terbukti pada AWS, MinIO serta R2. B04 mencakup file besar, restart, konflik dan checksum pada AWS serta endpoint khusus. Seluruh halaman bagian dicocokkan dengan jurnal. Hanya bagian yang kurang diulang. ETag multipart dan checksum komposit tidak menggantikan bukti isi penuh.

- [x] Rancang (spec): `/architect Bagian unggahan S3 per endpoint` · [0007](../specs/bte/0007-multipart-s3.md)
- [ ] /develop Bagian unggahan S3 per endpoint
    - [x] Daftar dan baca ke lokal (AC-1)
    - [x] Jurnal bagian, restart dan konflik (AC-2, AC-3)
- [ ] /check verify
- [ ] /test
- [ ] /check review
- [ ] /document

### 2. Rekonsiliasi setelah respons akhir hilang · in-progress

Bedakan hasil terbukti, belum terjadi, konflik dan belum pasti pada finalisasi, rename atau hapus.

**Done when:** Setelah balasan CompleteMultipartUpload hilang, periksa objek akhir dan versinya sebelum retry. Bila HTTP 200 diterima, periksa juga isi respons. Adopsi hasil cocok sekali, tahan konflik atau bukti ambigu. Sesi pengganti memakai nama tetap hanya bila sesi lama hilang, hasil pasti tidak ada dan operasi lama berhenti. Nol objek atau versi ganda.

- [x] Rancang (spec): `/architect Rekonsiliasi setelah respons akhir hilang` · [0007](../specs/bte/0007-multipart-s3.md)
- [ ] /develop Rekonsiliasi setelah respons akhir hilang
    - [x] Adopsi hasil akhir (AC-4)
    - [x] Bukti berhenti dan pergantian sesi (AC-5)
- [ ] /check verify
- [ ] /test
- [ ] /check review
- [ ] /document

## Pengembangan lokal dan kualifikasi akhir

[Handoff](018-bte-multipart-dan-rekonsiliasi/resume-report.md) · [Bukti pengembangan](018-bte-multipart-dan-rekonsiliasi/development-report.md)

Tahap lokal mencakup kontrak, adapter referensi, MinIO nyata di loopback, simulasi gangguan, regresi kedua aplikasi, review independen dan uji ulang. Scope hilir boleh menggunakan jalur lokal setelah tahap ini lulus. Kedua fitur tetap terbuka dan tidak dihitung selesai. Tidak ada aktivasi produk.

| AC | Bukti lokal yang diperlukan | Kualifikasi eksternal tersisa |
|---|---|---|
| AC-1 | Daftar dan baca MinIO ke berkas baru, penolakan izin dan konflik lokal | AWS dan R2 masing masing memerlukan prefiks sintetis, izin daftar dan baca serta hash sampel. Jalankan s3.py dengan --sandbox aws dan --sandbox r2 lalu cocokkan isi |
| AC-2 | Restart pada 4 GiB ditambah satu byte, pagination dan nomor bagian unik | Pada bucket AWS uji berversi, jalankan --sandbox aws dengan izin multipart dan daftar versi. Periksa 513 bagian tanpa PUT ganda |
| AC-3 | Penulis pesaing, checksum bagian, satu byte rusak dan izin biaya | Pada AWS uji, bandingkan SHA256 baca balik dan pastikan upaya kedua pada key yang sama ditolak tanpa mengubah versi |
| AC-4 | Putus balasan HTTP, Error dalam 200, XML terpotong dan adopsi satu versi | Pada AWS uji, hentikan proses sebelum balasan dipakai, pulihkan dua kali dan periksa satu versi saja |
| AC-5 | Sesi hilang, veto batal, bukti ambigu dan keputusan rename serta hapus | Tidak ada tambahan eksternal khusus untuk keputusan inti |

Kualifikasi AWS memerlukan izin biaya terpisah. Profil, batas dan perintah ada di laporan pengembangan. Jangan gunakan akun pribadi atau produksi.
