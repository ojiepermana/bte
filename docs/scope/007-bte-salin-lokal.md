# 007 · Salin lokal

**Pemilik** bte · **Fase** Alur lokal · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** M karena satu salinan harus tetap benar ketika proses dihentikan.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang dapat menyalin file lokal tanpa UI dan memeriksa hasilnya. Cakupan awal BTE-018 memakai satu sisi lokal. Bukti volume, protokol dan staging bertambah pada scope BTE berikutnya.

**ID utama** BTE-014, BTE-018

**Kontrak BTE terkait** BTE-001, BTE-002, BTE-003, BTE-004, BTE-005, BTE-006, BTE-008, BTE-009, BTE-010, BTE-012, BTE-017, BTE-019

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** AT08, AT12, TF06

**Prasyarat** [006 Reservasi dan konflik](006-bte-reservasi-dan-konflik.md). Reservasi dan nama tetap melindungi publikasi saat proses pulih.

**Paralel dan hambatan** Kedua worker bisa disiapkan bersamaan. Kekurangan ruang atau revisi berubah menghentikan salinan terkait.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Salinan lokal yang dapat dipulihkan | Alur lokal | done |
| 2 | Bukti integritas per versi akhir | Alur lokal | done |

## Alur lokal

### 1. Salinan lokal yang dapat dipulihkan · done

Selesaikan satu rencana nyata dari file lokal sampai hasil akhir menggunakan buffer terbatas dan host tanpa UI.

**Done when:** Daftar, baca dan tulis lokal bekerja tanpa internet. Setelah interupsi, hanya rentang sah yang dipakai kembali. Niat publikasi diperiksa sebelum mengulang. Hasil cocok dengan pembanding independen dan sumber tetap ada.

- [x] Rancang (spec): `/architect Salinan lokal yang dapat dipulihkan` · [0004](../specs/bte/0004-salin-lokal.md)
- [x] /develop Salinan lokal yang dapat dipulihkan
    - [x] Salinan langsung (AC-1)
    - [x] Pemulihan dan niat (AC-2)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 2. Bukti integritas per versi akhir · done

Pisahkan kelengkapan transport dari bukti isi, termasuk kemungkinan baca balik yang disetujui.

**Done when:** Bukti mencatat metode, algoritme, cakupan, pembanding, versi, waktu dan hasil. Satu byte berbeda mengisolasi hasil. Ukuran atau ETag multipart saja memberi status Terkirim · Belum terverifikasi dan menahan penghapusan.

- [x] Rancang (spec): `/architect Bukti integritas per versi akhir` · [0004](../specs/bte/0004-salin-lokal.md)
- [x] /develop Bukti integritas per versi akhir
    - [x] Bukti dan isolasi (AC-3)
    - [x] Izin dan bukti lemah (AC-4)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

## Bukti penyelesaian

[Kebijakan Blood](../../packages/bte/integrity.blood) · [Adapter lokal](../../shared/macos/LocalCopy.swift) · [Host contoh](../../tests/macos/CopyProbe.swift) · [Uji proses](../../tests/macos/local_copy.py)

[Verifikasi](007-bte-salin-lokal/development-report.md) · [Review](007-bte-salin-lokal/review-report.md) · [Penerimaan](007-bte-salin-lokal/test-report.md) · [Laporan akhir](007-bte-salin-lokal/final-report.md)

Bukti mencakup jalur lokal. AT08, AT12 dan TF06 menunggu pengujian produk.
