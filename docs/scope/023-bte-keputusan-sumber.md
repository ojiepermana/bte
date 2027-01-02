# 023 · Keputusan sumber

**Pemilik** bte · **Fase** Pengiriman · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena penghapusan dapat memengaruhi salinan terakhir.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang dapat meminta Salin, Pindahkan atau Salin dengan retensi dan menerima keputusan sumber terpisah per revisi. Hapus otomatis lintas klien tanpa koordinasi di luar P0.

**ID utama** BTE-016

**Kontrak BTE terkait** BTE-002, BTE-004, BTE-005, BTE-007, BTE-012, BTE-013, BTE-014, BTE-015, BTE-017

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** AT09, AT12, AT13, AT14, TF11, TF13, TF18

**Prasyarat** [006 Reservasi dan konflik](006-bte-reservasi-dan-konflik.md), [007 Salin lokal](007-bte-salin-lokal.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md), [015 Volume dan server file](015-bte-volume-dan-server-file.md), [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md). Reservasi eksklusif, bukti hasil dan pembatalan membatasi hapus. SFTP serta rekonsiliasi S3 membuktikan pemulihan saat hanya satu tujuan berhasil.

**Paralel dan hambatan** Profil dan staging bisa maju sendiri. Selama satu bukti belum sah, sumber tetap ada.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Keputusan simpan per revisi | Pengiriman | in-progress |
| 2 | Tenggat dan penghapusan terlindungi | Pengiriman | in-progress |

## Pengiriman

### 1. Keputusan simpan per revisi · in-progress · [spec 0008](../specs/bte/0008-keputusan-sumber.md)

Pertahankan semua tujuan wajib dan komitmen Salin lintas rencana. Sumber tanpa kontrol eksklusif hanya menawarkan Salin.

**Done when:** Satu hasil gagal, dilewati, batal, berubah atau belum terverifikasi menahan hapus. Jeda dan pembatalan saat hasil ambigu tetap melindungi sumber sesudah restart. SFTP berhasil dan S3 putus pada 72% mempertahankan 1 dari 2, hanya S3 dilanjutkan.

- [x] Rancang (spec): `/architect Keputusan simpan per revisi`

### 2. Tenggat dan penghapusan terlindungi · in-progress · [spec 0008](../specs/bte/0008-keputusan-sumber.md)

Hitung retensi 1 jam, 24 jam, 7 hari atau khusus sejak bukti tujuan terakhir. Ambil tenggat terjauh dan periksa kembali sebelum tindakan.

**Done when:** Pembatalan retensi mempertahankan sumber. Revisi pengganti, izin dicabut, tujuan hilang atau pembaca aktif menahan hapus. Tujuan tanpa versi memerlukan baca balik sah atau sumber disimpan. Dua permintaan bersamaan menghasilkan paling banyak satu hapus. Ulangi hapus tidak mengirim ulang.

- [x] Rancang (spec): `/architect Tenggat dan penghapusan terlindungi`

## Kualifikasi

Tahap pengembangan lokal, review dan pengujian terpisah dari kualifikasi layanan. Kedua fitur tetap terbuka, 0/2. Integrasi hilir lokal diizinkan sesudah gate lokal lulus. Kemampuan produksi tetap mati.

| AC | Bukti lokal wajib | Kualifikasi akhir dan batas |
|---|---|---|
| AC1 | Seluruh tujuan wajib, veto lintas rencana, pelepasan Salin eksplisit dan sumber tanpa kendali | Aturan inti sepenuhnya lokal |
| AC2 | SFTP loopback selesai, MinIO terputus pada 72%, restart hanya S3, jeda dan batal saat ambigu | Ulangi dengan bucket AWS sintetis berversi, hak multipart dan baca, serta server SFTP terkendali. Periksa jurnal, satu versi dan penghitung kirim. Bukti MinIO tidak mengesahkan AWS |
| AC3 | Tenggat maksimum, empat durasi, luapan, pembatalan | Perhitungan dan serialisasi lokal |
| AC4 | Revisi berubah, tujuan hilang, baca balik penuh, pencabutan izin, pembaca aktif | Pada NAS uji atau disk eksternal privat, lepas tujuan saat tenggat, pasang ulang dengan isi berubah, pastikan sumber tetap ada. Butuh perangkat dan izin operator. Untuk tujuan AWS periksa versi dan pencabutan hak dengan profil uji 018 |
| AC5 | Dua proses, cadangan lama, crash di kedua sisi efek dan retry tanpa transfer | Serialisasi lokal. Uji paket terpasang terpisah di 035 |

- [ ] Kualifikasi layanan untuk keputusan simpan
- [ ] Kualifikasi perangkat dan layanan untuk penghapusan
