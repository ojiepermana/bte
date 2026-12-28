# 032 · Profil dan perbandingan

**Pemilik** btfs · **Fase** Desktop · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena pilihan tersimpan dan pembuktian isi memiliki batas izin berbeda.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat membuka lagi pasangan lokasi atau membandingkan folder tanpa mutasi. Update dan Mirror menunggu P1, sinkronisasi dua arah P2.

**ID utama** BTFS-012, BTFS-014

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-004, BTE-006, BTE-014, BTE-017

**Uji terkait** TF14, TF16

**Prasyarat** [017 Inventaris dan operasi file](017-btfs-inventaris-dan-operasi-file.md), [029 Transfer per file](029-btfs-transfer-per-file.md). Inventaris dan rencana per file membedakan preferensi yang boleh disimpan dari persetujuan sekali pakai.

**Paralel dan hambatan** Kendali antrean bisa maju terpisah. Versi profil atau bukti isi yang tidak berlaku memerlukan pemeriksaan baru.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Profil transfer yang bisa ditinjau ulang | Desktop | planned |
| 2 | Perbandingan folder hanya baca | Desktop | planned |

## Desktop

### 1. Profil transfer yang bisa ditinjau ulang · planned · needs a decision

Simpan lokasi, arah, akar, filter, pengecualian, mode, konflik, verifikasi, batas dan preferensi jadwal tanpa menjalankan pekerjaan.

**Done when:** Peluncuran manual membuat inventaris serta pratinjau baru. Perubahan akun dan tujuan meminta izin baru tanpa mengalihkan rencana lama. Ekspor bebas rahasia, URI sesi dan persetujuan berisiko.

- [ ] Rancang (spec): `/architect Profil transfer yang bisa ditinjau ulang`

### 2. Perbandingan folder hanya baca · planned · needs a decision

Bedakan identik terbukti, kandidat sama, berbeda, hanya satu sisi, konflik dan tak diketahui dari path, tipe, ukuran, waktu dan bukti isi.

**Done when:** Nama, waktu dan ukuran sama hanya menjadi kandidat. Pemeriksaan isi berizin mengungkap perbedaan. Daftar tidak lengkap tetap ditandai dan tidak satu pun file berubah.

- [ ] Rancang (spec): `/architect Perbandingan folder hanya baca`
