# 006 · Reservasi dan konflik

**Pemilik** bte · **Fase** Fondasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** done

**Bobot** L karena dua proses dapat meminta hak berbeda atas file atau nama yang sama.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Host bisa menjaga sumber, file parsial, slot nama dan induknya selama pekerjaan masih membutuhkannya. Bukti dengan dua paket riil disediakan pada validasi bersama.

**ID utama** BTE-012, BTE-017

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-004, BTE-010

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** AT11, TF13

**Prasyarat** [004 Pencatatan pekerjaan](004-bte-pencatatan-pekerjaan.md). Status persisten membedakan pemilik, generasi dan kebutuhan yang belum selesai sesudah crash.

**Paralel dan hambatan** Kendali antrean dapat dikembangkan terpisah. Kepemilikan tidak pasti menahan hanya mutasi yang berkonflik.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Reservasi file lintas worker | Fondasi | done |
| 2 | Nama akhir terlindungi | Fondasi | done |

## Fondasi

### 1. Reservasi file lintas worker · done

Lindungi pembaca bersama dan mutasi eksklusif pada pengguna OS serta host yang sama. Format 1 mengikat hak ke pemilik dan generasi.

**Done when:** Registrasi gagal, jeda, restart, versi tak cocok atau penanda yatim tidak membebaskan file secara sepihak. Pindah, timpa, rename induk dan hapus tertahan sampai pemeriksaan ulang. Tidak ada antrean atau rahasia bersama.

- [x] Rancang (spec): `/architect Reservasi file lintas worker` · [0003](../specs/bte/0003-reservasi-lokal.md)
- [x] /develop Reservasi file lintas worker
    - [x] Pembaca dan mutasi (AC-1)
    - [x] Pemulihan dan isolasi (AC-2)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

### 2. Nama akhir terlindungi · done

Pertahankan pilihan nama baru sebagai bawaan, dengan tanya, lewati, bandingkan dan timpa berizin bila aman.

**Done when:** Konflik kapitalisasi, Unicode, alias, tautan berputar, jalur keluar akar dan tujuan di dalam pohon sumber terdeteksi. Sesudah crash nama tetap sama. Slot yang direbut atau tanpa jaminan aman menghentikan publikasi.

- [x] Rancang (spec): `/architect Nama akhir terlindungi` · [0003](../specs/bte/0003-reservasi-lokal.md)
- [x] /develop Nama akhir terlindungi
    - [x] Kebijakan nama (AC-3)
    - [x] Publikasi dan restart (AC-4)
- [x] /check verify
- [x] /test
- [x] /check review
- [x] /document

## Bukti penyelesaian

[Kebijakan Blood](../../packages/bte/reservation.blood) · [Tes Blood](../../packages/bte/reservation_tests.blood) · [Adapter macOS](../../shared/macos/) · [Dua proses](../../tests/macos/reservations.py)

[Verifikasi](006-bte-reservasi-dan-konflik/development-report.md) · [Review dan perbaikan](006-bte-reservasi-dan-konflik/review-report.md) · [Penerimaan](006-bte-reservasi-dan-konflik/test-report.md) · [Laporan akhir](006-bte-reservasi-dan-konflik/final-report.md)

AT11 dan TF13 tetap menunggu alur produk. Pengujian dua paket terpasang masuk 035.
