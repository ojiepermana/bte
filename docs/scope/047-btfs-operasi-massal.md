# 047 · Operasi massal

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena banyak objek dapat berubah secara parsial.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat meninjau dampak operasi banyak file dan versi. P0 tetap membatasi pengelolaan objek pada operasi dasar.

**ID utama** BTFS-023

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-006, BTE-012, BTE-013, BTE-014, BTE-017

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [022 Lokasi dan objek](022-btfs-lokasi-dan-objek.md), [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md). Informasi versi, paginasi dan hak dari paket P0 memungkinkan simulasi lengkap.

**Paralel dan hambatan** Update dapat maju terpisah. Revisi atau izin berubah menahan item terkait.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Metadata massal dan pemulihan versi | Lanjutan | planned |
| 2 | Daftar checksum dan rename massal | Lanjutan | planned |

## Lanjutan

### 1. Metadata massal dan pemulihan versi · planned · needs a decision

Tampilkan simulasi perubahan metadata dan pemulihan versi sebelum konfirmasi.

**Done when:** Versi yang dituju dan dampak tiap perubahan terlihat. Item yang berubah sejak pratinjau tertahan dan hasil parsial dapat diperiksa per objek.

- [ ] Rancang (spec): `/architect Metadata massal dan pemulihan versi`

### 2. Daftar checksum dan rename massal · planned · needs a decision

Tinjau nama akhir dan bukti isi sekumpulan file sebelum perubahan.

**Done when:** Daftar checksum membedakan bukti tersedia dan tidak tersedia. Simulasi mendeteksi benturan. Rename yang tidak atomik ditampilkan apa adanya dan tidak menghapus objek lama secara terselubung.

- [ ] Rancang (spec): `/architect Daftar checksum dan rename massal`
