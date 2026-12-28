# 051 · Platform tambahan BTFS

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P1 · **Platform** Linux, Windows · **Status** planned

**Bobot** L karena izin file, rendering dan siklus worker berbeda tiap OS.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna Linux dan Windows dapat memakai BTFS setelah setiap platform terbukti. Kualifikasi ini berada di luar rilis pertama macOS.

**ID utama** BTFS-024

**Kontrak BTE yang dipakai** BTE-001, BTE-017, BTE-019, BTE-020

**Uji terkait** B01, B02, B03, B04, B05

**Prasyarat** [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md). Kandidat macOS BTFS menjadi acuan operasi dan pemulihan yang harus dipertahankan.

**Paralel dan hambatan** Kedua OS dapat maju terpisah dari BDSM. Gagal pada satu platform menahan aktivasi platform itu.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Kualifikasi BTFS pada Linux | Lanjutan | planned |
| 2 | Kualifikasi BTFS pada Windows | Lanjutan | planned |

## Lanjutan

### 1. Kualifikasi BTFS pada Linux · planned · needs a decision

Nilai dua panel, aksesibilitas, siklus worker, penyimpanan rahasia dan koordinasi file di Linux.

**Done when:** B01 sampai B05 dan provider wajib termasuk GCS dibuktikan pada Linux. Paket mandiri dapat dipasang, dipulihkan, diperbarui dan dilepas dengan menjaga hasil serta reservasi pihak lain.

- [ ] Rancang (spec): `/architect Kualifikasi BTFS pada Linux`

### 2. Kualifikasi BTFS pada Windows · planned · needs a decision

Nilai dua panel, aksesibilitas, siklus worker, penyimpanan rahasia dan koordinasi file di Windows.

**Done when:** B01 sampai B05 dan provider wajib termasuk GCS dibuktikan pada Windows. Paket mandiri dapat dipasang, dipulihkan, diperbarui dan dilepas dengan menjaga hasil serta reservasi pihak lain.

- [ ] Rancang (spec): `/architect Kualifikasi BTFS pada Windows`
