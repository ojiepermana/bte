# 031 · Antrean dan pemantauan

**Pemilik** btfs · **Fase** Desktop · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena satu antrean memuat hasil per lokasi dan fase.

[Indeks dan progres](index.md) · [BTFS](../btfs.md) · [BTE](../bte.md)

Pengguna dapat mengendalikan pekerjaan dan membuka pemulihan yang benar dari laci atau notifikasi. Jadwal berulang menunggu P1.

**ID utama** BTFS-010, BTFS-015

**Kontrak BTE yang dipakai** BTE-005, BTE-007, BTE-008, BTE-009, BTE-010, BTE-011, BTE-012, BTE-013, BTE-014, BTE-015, BTE-016, BTE-019

**Uji terkait** B01, TF09, TF11, TF12, TF17, TF18, TF19

**Prasyarat** [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md), [027 Transfer antarremote](027-btfs-transfer-antarremote.md), [029 Transfer per file](029-btfs-transfer-per-file.md). Antrean BTE, staging dan transfer banyak tujuan memasok kondisi nyata untuk ringkasan.

**Paralel dan hambatan** Profil dan perbandingan dapat berjalan bersamaan. Jadwal habis atau izin kedaluwarsa menunggu keputusan baru.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Jadwal satu kali dan kendali BTFS | Desktop | planned |
| 2 | Monitor, riwayat dan notifikasi lokasi | Desktop | planned |

## Desktop

### 1. Jadwal satu kali dan kendali BTFS · planned

Kelola jeda, lanjut, retry, batal, prioritas dan laju terpisah per arah, aplikasi, profil serta pekerjaan.

**Done when:** Usulan dua aktif global, dua per koneksi dan satu staging tunduk batas terkecil. Jeda bertahan, jendela satu kali yang terlewat meminta waktu baru dan batal saat publikasi memeriksa hasil sebelum status akhir. Objek final tidak dihapus.

- [ ] Kembangkan: `/develop Jadwal satu kali dan kendali BTFS`

### 2. Monitor, riwayat dan notifikasi lokasi · planned

Ringkas koneksi, grup, file, tujuan, tahap, laju, ruang, byte ulang, verifikasi dan keputusan sumber. Sediakan tindakan pemulihan per item.

**Done when:** Jumlah sesuai manifest. Menutup laci tidak menghentikan transfer. Notifikasi lokal berizin disatukan per grup, membuka item yang tepat dan menyamarkan detail. Ekspor setelah putus akun tetap bersih. Tidak ada pemeriksaan semua server saat diam.

- [ ] Kembangkan: `/develop Monitor, riwayat dan notifikasi lokasi`
