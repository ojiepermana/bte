# 018 · Multipart dan rekonsiliasi

**Pemilik** bte · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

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
| 1 | Bagian unggahan S3 per endpoint | Akses | planned |
| 2 | Rekonsiliasi setelah respons akhir hilang | Akses | planned |

## Akses

### 1. Bagian unggahan S3 per endpoint · planned · needs a decision

Kenali region, endpoint, gaya alamat, kondisi tulis, versi, izin dan checksum. Lindungi ID sesi serta bukti setiap bagian.

**Done when:** Daftar dan baca menuju lokal terbukti pada AWS, MinIO serta R2. B04 mencakup file besar, restart, konflik dan checksum pada AWS serta endpoint khusus. Seluruh halaman bagian dicocokkan dengan jurnal. Hanya bagian yang kurang diulang. ETag multipart dan checksum komposit tidak menggantikan bukti isi penuh.

- [ ] Rancang (spec): `/architect Bagian unggahan S3 per endpoint`

### 2. Rekonsiliasi setelah respons akhir hilang · planned · needs a decision

Bedakan hasil terbukti, belum terjadi, konflik dan belum pasti pada finalisasi, rename atau hapus.

**Done when:** Setelah balasan CompleteMultipartUpload hilang, periksa objek akhir dan versinya sebelum retry. Bila HTTP 200 diterima, periksa juga isi respons. Adopsi hasil cocok sekali, tahan konflik atau bukti ambigu. Sesi pengganti memakai nama tetap hanya bila sesi lama hilang, hasil pasti tidak ada dan operasi lama berhenti. Nol objek atau versi ganda.

- [ ] Rancang (spec): `/architect Rekonsiliasi setelah respons akhir hilang`
