# 017 · Inventaris dan operasi file

**Pemilik** btfs · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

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
| 1 | Inventaris lengkap dan pengecualian | Akses | done |
| 2 | Mutasi file secara eksplisit | Akses | done |

## Akses

### 1. Inventaris lengkap dan pengecualian · done

Tampilkan akar, akun, halaman, filter nama, pola, jenis, ukuran, waktu dan status pencarian rekursif.

**Done when:** Batal, folder tak terbaca, perubahan saat pemindaian dan halaman hilang menghasilkan status parsial. Pilih semua memerlukan daftar lengkap. Pilihan induk dan anak dihitung sekali. Symlink tidak diikuti secara bawaan dan benturan nama terlihat.

- [x] Rancang (spec) [0004](../specs/btfs/0004-inventaris.md)

### 2. Mutasi file secara eksplisit · done

Tawarkan atribut, path tersamarkan, checksum, buat folder, rename dan hapus sesuai kemampuan. Hindari eksekusi isi remote otomatis.

**Done when:** Sebelum hapus, lokasi, akun, jumlah, byte dan kemungkinan pemulihan terlihat. Akar profil, jalur keluar akar, revisi berubah, reservasi aktif atau tiadanya hak eksklusif menghalangi mutasi dari semua pintu masuk.

- [x] Kembangkan: `/develop Mutasi file secara eksplisit`

## Bukti bersama untuk kedua fitur

- [x] /check verify · [Panel dan worker](017-btfs-inventaris-dan-operasi-file/development-report.md)
- [x] /check review · [Persetujuan independen](017-btfs-inventaris-dan-operasi-file/review-report.md)
- [x] /test · [Uji penerimaan lokal](017-btfs-inventaris-dan-operasi-file/test-report.md)
- [x] /document · [Catatan perubahan](../../CHANGELOG.md)

[Kode](../../apps/btfs/inventory.m) · [Verifikasi](017-btfs-inventaris-dan-operasi-file/development-report.md) · [Review](017-btfs-inventaris-dan-operasi-file/review-report.md) · [Uji](017-btfs-inventaris-dan-operasi-file/test-report.md) · [Laporan](017-btfs-inventaris-dan-operasi-file/final-report.md)
