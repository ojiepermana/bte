# 005 · Fondasi desktop

**Pemilik** root · **Fase** Fondasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** M karena aksesibilitas dan pembaruan daftar dipakai di dua bentuk jendela.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Kedua desktop dapat menampilkan daftar dan tindakan dalam Bahasa Indonesia dengan Blood UI. Worker dan BTE tetap bebas komponen visual. Alur khusus produk menyusul.

**Tanggung jawab** Dasar visual bagian 4 BDSM dan bagian 3 BTFS. Setiap desktop membuktikan B01 secara mandiri.

**Batas bersama** BTE tanpa UI. BDSM dan BTFS memiliki host terpisah.

**Uji terkait** B01

**Prasyarat** [002 Standar workspace](002-root-standar-workspace.md). Workspace yang dapat diperiksa memberi dasar komponen desktop terpisah dari library.

**Paralel dan hambatan** Kontrak dan pencatatan BTE dapat berjalan bersamaan. Kendala fokus atau pembaca layar menahan pemakaian komponen terdampak.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Komponen Blood UI yang dapat diakses | Fondasi | in-progress |
| 2 | Daftar aktif hemat pembaruan | Fondasi | in-progress |

## Fondasi

### 1. Komponen Blood UI yang dapat diakses · in-progress

Tetapkan dasar visual bersama untuk daftar virtual, navigasi, label, fokus dan status.

**Done when:** Di kedua tema, keyboard dan pembaca layar menjangkau aksi berlabel. Kontras teks normal minimal 4,5 banding 1, teks dapat diperbesar dan gerakan dapat dikurangi. Status terbaca tanpa warna.

- [x] Rancang (spec): `/architect Komponen Blood UI yang dapat diakses` · [0003](../specs/_root/0003-fondasi-desktop.md)
- [x] /develop Komponen Blood UI yang dapat diakses
    - [x] Aksi dan fokus (AC-1)
    - [x] Tampilan (AC-2)
- [x] /check verify
- [x] /test
- [x] /check review
- [ ] /document

### 2. Daftar aktif hemat pembaruan · in-progress

Sediakan daftar yang tetap dapat dipakai saat pekerjaan berubah. B01 penuh menunggu progres dari worker produk.

**Done when:** Hanya baris terlihat yang dirender. Progres diperbarui maksimal 5 kali per detik, laju 2 kali dan ETA sekali. Perubahan status penting langsung terlihat.

- [x] Kembangkan: `/develop Daftar aktif hemat pembaruan` · [0003](../specs/_root/0003-fondasi-desktop.md)
    - [x] Rentang tampilan (AC-3)
    - [x] Pembatas waktu (AC-4)
- [x] /check verify
- [x] /test
- [x] /check review
- [ ] /document
