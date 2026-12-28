# 024 · Antrean dan batas laju

**Pemilik** bdsm · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** M karena unduhan dan pengiriman menggunakan kuota yang sama per arah.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat memprioritaskan unduhan dan menjadwalkan pengiriman. Batas BDSM hanya berlaku untuk worker miliknya. Bukti beban gabungan menunggu alur pengiriman.

**ID utama** BDSM-014

**Kontrak BTE yang dipakai** BTE-007, BTE-008, BTE-009, BTE-010, BTE-011, BTE-015

**Uji terkait** AT03, AT15, AT16, AT17

**Prasyarat** [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md), [013 Segmen dan pemulihan](013-bdsm-segmen-dan-pemulihan.md). Penjadwal BTE dan kendali HTTP menyediakan keadaan yang bisa dipulihkan serta ukuran laju nyata.

**Paralel dan hambatan** Keputusan sumber dapat maju paralel. Jadwal, jaringan, daya atau jeda manual dapat menahan pekerjaan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Jadwal dan kuota BDSM | Pengiriman | done |
| 2 | Retry HTTP yang terukur | Pengiriman | done |

## Pengiriman

### 1. Jadwal dan kuota BDSM · done

Terapkan jendela lintas tengah malam dengan zona pilihan dan UTC. Hitung unduhan, unggahan serta baca balik menurut arah, global dan per file.

**Done when:** Batas awal tiga unduhan, dua pengiriman dan maksimal dua per tujuan dipatuhi. Koneksi berbayar dapat menahan pengiriman. Setelah lebih dari 72 jam offline, hanya jendela sah berikut dipakai. Jeda manual bertahan tanpa duplikasi.

- [x] Rancang (spec): `/architect Jadwal dan kuota BDSM` · [0004](../specs/bdsm/0004-antrean.md)
- [x] /develop Jadwal dan kuota BDSM

### 2. Retry HTTP yang terukur · done

Jelaskan kapan pemulihan otomatis layak dan kapan pengguna harus memulihkan akses.

**Done when:** 429, 503 dan timeout aman menghormati Retry-After, menurunkan konkurensi dan memakai maksimal lima retry berjeda meningkat dengan variasi acak. Menunggu login, jaringan dan waktu tidak mengurangi jatah.

- [x] Kembangkan: `/develop Retry HTTP yang terukur`

## Bukti bersama 024

- [x] /check verify
- [x] /check review
- [x] /test
- [x] /document

[Bukti pengembangan](024-bdsm-antrean-dan-batas-laju/development-report.md) · [Review](024-bdsm-antrean-dan-batas-laju/review-report.md) · [Uji](024-bdsm-antrean-dan-batas-laju/test-report.md) · [Hasil](024-bdsm-antrean-dan-batas-laju/final-report.md)
