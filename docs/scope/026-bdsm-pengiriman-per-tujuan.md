# 026 · Pengiriman per tujuan

**Pemilik** bdsm · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena hasil lokal dan tiap pengiriman dapat berada pada keadaan berbeda.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat mengirim beberapa hasil final dan mengulangi satu tujuan tanpa mengunduh ulang. Pengiriman otomatis menyusul. File web parsial tidak pernah ikut.

**ID utama** BDSM-011, BDSM-012

**Kontrak BTE yang dipakai** BTE-002, BTE-003, BTE-004, BTE-005, BTE-006, BTE-007, BTE-008, BTE-009, BTE-010, BTE-011, BTE-012, BTE-013, BTE-014, BTE-015, BTE-016, BTE-017, BTE-018

**Uji terkait** AT08, AT09, AT10, AT11, AT12, AT13, AT14

**Prasyarat** [021 Profil tujuan](021-bdsm-profil-tujuan.md), [023 Keputusan sumber](023-bte-keputusan-sumber.md), [024 Antrean dan batas laju](024-bdsm-antrean-dan-batas-laju.md). Profil yang telah diuji, keputusan sumber dan kuota worker diperlukan sebelum konfirmasi pengiriman.

**Paralel dan hambatan** Transfer antarremote BTFS dapat maju sendiri. File lokal hilang atau berubah meminta pemeriksaan pengguna.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Kirim manual dari hasil final | Pengiriman | planned |
| 2 | Pemulihan per tujuan BDSM | Pengiriman | planned |
| 3 | Pilihan retensi hasil unduhan | Pengiriman | planned |

## Pengiriman

### 1. Kirim manual dari hasil final · planned · needs a decision

Tinjau generasi, sidik isi, akun, tujuan, nama, rute, volume data, biaya baca balik dan konflik sebelum konfirmasi.

**Done when:** Salin ke folder, FTP, FTPS dan SFTP memberi isi cocok dengan sumber tetap ada. Nama baru menjadi bawaan dan bertahan saat crash. Slot berubah menahan tindakan. Pengulangan pesan mengacu pada permintaan sama.

- [ ] Rancang (spec): `/architect Kirim manual dari hasil final`

### 2. Pemulihan per tujuan BDSM · planned

Pisahkan status unduhan, setiap tujuan dan keputusan lokal, termasuk saat hasil akhir multipart tidak diterima.

**Done when:** Saat SFTP berhasil dan S3 putus pada 72%, tampil Unduhan selesai · 1 dari 2 tujuan berhasil · Lokal disimpan. Setelah restart hanya S3 dilanjutkan, tanpa permintaan unduh web baru atau kirim ulang SFTP. Respons akhir hilang memicu pemeriksaan objek sebelum retry, tanpa duplikasi.

- [ ] Kembangkan: `/develop Pemulihan per tujuan BDSM`

### 3. Pilihan retensi hasil unduhan · planned

Tampilkan Salin, Pindahkan, Salin dengan retensi, tenggat, batal penghapusan dan alasan menahan sumber.

**Done when:** Bukti ukuran saja menampilkan Terkirim · Belum terverifikasi. NAS hilang, file pengganti atau SFTP tanpa versi dan tanpa baca balik sah mempertahankan sumber. Hapus baru layak setelah semua bukti sah. Ulangi hapus tidak mengunggah ulang. Batal retensi menjaga hasil.

- [ ] Kembangkan: `/develop Pilihan retensi hasil unduhan`
