# 043 · Koneksi tambahan

**Pemilik** btfs · **Fase** Lanjutan · **Prioritas** P1 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena tujuh jenis koneksi harus terbukti pada arah yang ditawarkan.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat membuka lokasi tambahan di panel BTFS. Dukungan pada satu lokasi tidak otomatis mengaktifkan lokasi lainnya.

**ID utama** BTFS-022

**Kontrak BTE yang dipakai** BTE-003, BTE-006, BTE-019, BTE-023

**Bukti** Kriteria PRD untuk ID terkait tanpa nomor uji khusus.

**Prasyarat** [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md), [038 Adapter tambahan](038-bte-adapter-tambahan.md). Paket BTFS dan matriks adapter P1 menyediakan konteks uji per akun serta arah.

**Paralel dan hambatan** Pengujian per layanan bisa paralel. Layanan yang gagal tetap nonaktif tanpa menghalangi koneksi lain.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Lokasi dan arah tambahan BTFS | Lanjutan | planned |

## Lanjutan

### 1. Lokasi dan arah tambahan BTFS · planned

Kualifikasi WebDAV, SMB langsung, Google Drive, OneDrive, Dropbox, Backblaze B2 dan Azure Blob dalam panel serta profil.

**Done when:** Tiap layanan membuktikan izin minimum, navigasi, daftar lengkap, arah transfer, pemulihan gangguan dan bukti hasil yang ditawarkan. Arah yang ditolak menampilkan alasan dan tidak memutasi data.

- [ ] Kembangkan: `/develop Lokasi dan arah tambahan BTFS`
