# 055 · Sinkronisasi dua arah

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P2 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena konflik edit dan hapus dapat menghilangkan versi yang sah.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat menilai perubahan kedua sisi terhadap keadaan terakhir yang berhasil. Persetujuan Mirror tidak berlaku untuk operasi ini.

**ID utama** BTFS-025

**Kontrak BTE yang dipakai** BTE-002, BTE-004, BTE-012, BTE-014, BTE-017

**Uji terkait** TF25

**Prasyarat** [044 Update satu arah](044-btfs-update-satu-arah.md). Update menyediakan perbandingan dan penerapan perubahan terpilih tanpa menghapus item ekstra.

**Paralel dan hambatan** Agent dan CLI bukan syarat pembuktian konflik. Tanpa acuan tepercaya, hanya perbandingan tersedia.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Acuan pasangan dan konflik dua arah | Lanjutan | planned |

## Lanjutan

### 1. Acuan pasangan dan konflik dua arah · planned · needs a decision

Bedakan file baru, diubah dan dihapus sejak keadaan bersama terakhir yang dapat dipercaya.

**Done when:** TF25 menampilkan konflik saat dua sisi mengubah file atau satu menghapus ketika sisi lain mengubah. Kedua versi disimpan atau menunggu keputusan. Acuan hilang dibangun ulang lewat perbandingan tanpa kehilangan isi otomatis.

- [ ] Rancang (spec): `/architect Acuan pasangan dan konflik dua arah`
