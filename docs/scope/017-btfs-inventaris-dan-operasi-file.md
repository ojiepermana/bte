# 017 · Inventaris dan operasi file

**Pemilik** btfs · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena pencarian parsial harus dibedakan dari inventaris lengkap.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat mencari, memilih serta mengelola file tanpa melewati batas lokasi. Penghapusan eksplisit terpisah dari pembersihan sumber dan Mirror.

**ID utama** BTFS-005

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-006, BTE-012, BTE-014, BTE-017, BTE-018

**Uji terkait** TF03, TF04, TF05, TF07, TF13

**Prasyarat** [014 Izin dan koneksi](014-btfs-izin-dan-koneksi.md). Profil dan kontrol worker menetapkan akar, hak serta persetujuan untuk tiap tindakan.

**Paralel dan hambatan** Site Manager dapat maju terpisah. Inventaris parsial menutup tindakan berisiko. Hanya subset Salin yang ditinjau ulang boleh diteruskan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Inventaris lengkap dan pengecualian | Akses | planned |
| 2 | Mutasi file secara eksplisit | Akses | planned |

## Akses

### 1. Inventaris lengkap dan pengecualian · planned · needs a decision

Tampilkan akar, akun, halaman, filter nama, pola, jenis, ukuran, waktu dan status pencarian rekursif.

**Done when:** Batal, folder tak terbaca, perubahan saat pemindaian dan halaman hilang menghasilkan status parsial. Pilih semua memerlukan daftar lengkap. Pilihan induk dan anak dihitung sekali. Symlink tidak diikuti secara bawaan dan benturan nama terlihat.

- [ ] Rancang (spec): `/architect Inventaris lengkap dan pengecualian`

### 2. Mutasi file secara eksplisit · planned

Tawarkan atribut, path tersamarkan, checksum, buat folder, rename dan hapus sesuai kemampuan. Hindari eksekusi isi remote otomatis.

**Done when:** Sebelum hapus, lokasi, akun, jumlah, byte dan kemungkinan pemulihan terlihat. Akar profil, jalur keluar akar, revisi berubah, reservasi aktif atau tiadanya hak eksklusif menghalangi mutasi dari semua pintu masuk.

- [ ] Kembangkan: `/develop Mutasi file secara eksplisit`
