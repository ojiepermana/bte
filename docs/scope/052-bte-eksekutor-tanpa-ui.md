# 052 · Eksekutor tanpa UI

**Pemilik** bte · **Fase** Lanjutan · **Prioritas** P2 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena kepemilikan harus tetap tunggal saat konfirmasi hilang.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang dapat menjalankan BTE dari konsumen agent tanpa UI. Pendaftaran agent, akses dan kendali jarak jauh tetap milik BTFS. Adapter P2 diuji terpisah.

**ID utama** BTE-024

**Kontrak BTE terkait** BTE-001, BTE-004, BTE-005, BTE-007, BTE-010, BTE-013, BTE-016, BTE-017, BTE-019

**Konsumen** BTFS.

**Uji terkait** TF27

**Prasyarat** [004 Pencatatan pekerjaan](004-bte-pencatatan-pekerjaan.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md), [023 Keputusan sumber](023-bte-keputusan-sumber.md). Catatan persisten, perintah berversi dan keputusan sumber mencegah dua pemilik menjalankan efek yang sama.

**Paralel dan hambatan** Kualifikasi adapter dapat maju sendiri. Bukti kepemilikan tidak lengkap menahan eksekusi lokal.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Kepemilikan tunggal konsumen agent | Lanjutan | planned |

## Lanjutan

### 1. Kepemilikan tunggal konsumen agent · planned · needs a decision

Bedakan permintaan terkirim, diterima persisten dan belum pasti dengan ID pekerjaan yang tetap.

**Done when:** Saat balasan hilang, konsumen tanpa UI dapat memeriksa ID yang sama. Tidak ada eksekusi ganda atau pengambilalihan otomatis. Setelah penerimaan terbukti, hanya pemilik sah yang dapat memajukan pekerjaan.

- [ ] Rancang (spec): `/architect Kepemilikan tunggal konsumen agent`
