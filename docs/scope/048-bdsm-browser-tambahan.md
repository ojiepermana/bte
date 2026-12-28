# 048 · Browser tambahan

**Pemilik** bdsm · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena izin dan jalur distribusi browser berbeda.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat memakai Firefox setelah kualifikasi dan melihat hasil evaluasi Safari. Dukungan Safari belum diputuskan.

**ID utama** BDSM-017

**Kontrak BTE yang dipakai** BTE-001, BTE-019

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [019 Bantuan Chromium](019-bdsm-bantuan-chromium.md), [033 Rilis macOS BDSM](033-bdsm-rilis-macos-bdsm.md). Batas serah terima Chromium dan paket BDSM P0 menyediakan acuan izin, kegagalan host dan pemulihan.

**Paralel dan hambatan** Kualifikasi tiap browser dapat maju terpisah. Batas izin atau distribusi yang belum terjawab menahan aktivasi.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Jalur unduhan Firefox | Lanjutan | planned |
| 2 | Kelayakan Safari | Lanjutan | planned |

## Lanjutan

### 1. Jalur unduhan Firefox · planned · needs a decision

Pertahankan tindakan eksplisit, kepastian akses dan penanganan kandidat ganda.

**Done when:** Izin, distribusi, aksesibilitas dan pemulihan Firefox terbukti. Host tidak tersedia mempertahankan unduhan browser. Pesan ganda menghasilkan satu pekerjaan tanpa ekspor sesi.

- [ ] Rancang (spec): `/architect Jalur unduhan Firefox`

### 2. Kelayakan Safari · planned · needs a decision

Tentukan apakah serah terima dengan izin minimum dan pemulihan yang setara bisa didukung.

**Done when:** Keputusan dukungan memiliki bukti izin, paket, aksesibilitas dan perilaku saat akses gagal. Tanpa bukti yang memadai, integrasi tetap tidak aktif.

- [ ] Rancang (spec): `/architect Kelayakan Safari`
