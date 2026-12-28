# 004 · Pencatatan pekerjaan

**Pemilik** bte · **Fase** Fondasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** L karena pemulihan harus konsisten di antara efek eksternal dan catatan persisten.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Pengembang dapat memulihkan satu pekerjaan per tujuan dari penyimpanan host. BTE menentukan data dan jaminannya. Setiap worker kelak membuktikan penyimpanan dan migrasi sendiri.

**ID utama** BTE-005, BTE-008, BTE-009, BTE-010, BTE-019

**Kontrak BTE terkait** BTE-001, BTE-004

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** B02

**Prasyarat** [003 Kontrak transfer](003-bte-kontrak-transfer.md). Kontrak rencana menetapkan revisi, izin dan tujuan yang perlu disimpan.

**Paralel dan hambatan** Pekerjaan desktop dapat berlanjut. Tanpa pemilik sah atau bila migrasi gagal, mutasi berhenti.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Model data pekerjaan dan bukti | Fondasi | done |
| 2 | Checkpoint transfer yang terbukti | Fondasi | done |
| 3 | Peristiwa dan alasan pemulihan | Fondasi | done |

## Fondasi

### 1. Model data pekerjaan dan bukti · done

Hubungkan permintaan, grup, rencana, pekerjaan, percobaan, versi keadaan, niat, bukti dan keputusan sumber tanpa skema aplikasi dalam inti.

**Done when:** Penerimaan hanya diakui setelah tersimpan. Satu eksekutor sah mengubah tiap pekerjaan. Pemilik lama tertolak. Keberhasilan satu tujuan bertahan meski tujuan kedua putus dan riwayat disembunyikan.

- [x] Rancang (spec): `/architect Model data pekerjaan dan bukti` · [0002](../specs/bte/0002-jurnal-pekerjaan.md)
- [x] /develop Model data pekerjaan dan bukti
    - [x] Transaksi dan pagar pemilik (AC-1)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 2. Checkpoint transfer yang terbukti · done

Batasi kemajuan tersimpan pada rentang 64 bit atau bagian yang diakui. Bedakan checkpoint transfer dari pemeliharaan WAL oleh host.

**Done when:** Interupsi sebelum dan sesudah flush tidak mengakui byte tentatif. Revisi, sesi terlindungi dan niat publikasi pulih. Sasaran pencatatan 2 detik atau 16 MiB perubahan mengikuti batas yang tercapai dahulu.

- [x] Rancang (spec): `/architect Checkpoint transfer yang terbukti` · [0002](../specs/bte/0002-jurnal-pekerjaan.md)
- [x] /develop Checkpoint transfer yang terbukti
    - [x] Rentang dan niat (AC-2)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 3. Peristiwa dan alasan pemulihan · done

Konsumen dapat mengejar perubahan dari snapshot dan nomor urut tanpa menebak efek kegagalan.

**Done when:** Duplikat tidak menambah byte unik. Total tak diketahui tidak memunculkan persentase palsu. Laju, tahap, percobaan, kepastian efek dan tindakan membedakan izin, jaringan, integritas dan hasil ambigu tanpa membuka rahasia.

- [x] Rancang (spec): `/architect Peristiwa dan alasan pemulihan` · [0002](../specs/bte/0002-jurnal-pekerjaan.md)
- [x] /develop Peristiwa dan alasan pemulihan
    - [x] Snapshot dan kegagalan (AC-3, AC-4)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

## Bukti penyelesaian

[Jurnal](../../packages/bte/journal.blood) · [Tes Blood](../../packages/bte/journal_tests.blood) · [Uji restart](../../tests/macos/journal.py) · [Panduan](../../README.md#jurnal-pekerjaan-bte)

[Verifikasi](004-bte-pencatatan-pekerjaan/development-report.md) · [Review](004-bte-pencatatan-pekerjaan/review-report.md) · [Penerimaan](004-bte-pencatatan-pekerjaan/test-report.md) · [Laporan akhir](004-bte-pencatatan-pekerjaan/final-report.md)

B02 tetap menunggu worker dan uji rilis setiap produk.
