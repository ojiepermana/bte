# 003 · Kontrak transfer

**Pemilik** bte · **Fase** Fondasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** M karena dua aplikasi harus menafsirkan identitas dan izin secara sama.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Konsumen dapat meminta simulasi dan membekukan satu rencana per revisi. BTE bebas UI, skema produk dan SDK konkret. Pilihan akun, aturan bisnis dan unduhan web tetap milik aplikasi.

**ID utama** BTE-001, BTE-002, BTE-003, BTE-004, BTE-006

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** B05, TF01

**Prasyarat** [002 Standar workspace](002-root-standar-workspace.md). Standar workspace memungkinkan kontrak diuji tanpa menjalankan desktop.

**Paralel dan hambatan** Fondasi Blood UI dapat berjalan terpisah. Bila identitas atau izin belum terbukti, rute terkait tertahan.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Batas host dan versi BTE | Fondasi | in-progress |
| 2 | Identitas sumber dan tujuan | Fondasi | in-progress |
| 3 | Pratinjau dan rencana tetap | Fondasi | in-progress |

## Fondasi

### 1. Batas host dan versi BTE · in-progress

Pengembang dapat memakai library yang sama dari host berbeda tanpa memanggil aplikasi lain.

**Done when:** Konsumen tanpa UI dapat memuat konfigurasi adapter sendiri. Versi BTE, adapter, IPC dan format reservasi bisa dikenali. Perubahan makna membutuhkan versi mayor serta jalur migrasi. B05 dan TF01 memeriksa paket saat kandidat tersedia.

- [x] Rancang (spec): `/architect Batas host dan versi BTE` · [0001](../specs/bte/0001-kontrak-transfer.md)
- [x] /develop Batas host dan versi BTE
    - [x] Konfigurasi dan versi di probe (AC-1)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document

### 2. Identitas sumber dan tujuan · in-progress

Bedakan identitas file dari namanya dan kaitkan tujuan dengan versi profil, akun, akar serta kemampuan bertanggal.

**Done when:** Alias sumber ditolak. Penggantian revisi berukuran sama menggagalkan lanjut. Pergantian akun, endpoint atau volume membatalkan bukti lama dan meminta izin baru.

- [x] Rancang (spec): `/architect Identitas sumber dan tujuan` · [0001](../specs/bte/0001-kontrak-transfer.md)
- [x] /develop Identitas sumber dan tujuan
    - [x] Identitas dan validitas bukti (AC-2)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document

### 3. Pratinjau dan rencana tetap · in-progress

Tampilkan biaya dan konflik sebelum mengikat grup, revisi, tujuan unik, mode, retensi, jadwal, izin dan metode.

**Done when:** Simulasi tanpa tulis menyebut arah, byte, ruang, koneksi dan sebab penolakan. Nilai tak diketahui tetap jelas. Permintaan identik memakai ID lama, muatan berbeda dengan ID sama ditolak dan aturan baru tidak mengalihkan rencana.

- [x] Rancang (spec): `/architect Pratinjau dan rencana tetap` · [0001](../specs/bte/0001-kontrak-transfer.md)
- [x] /develop Pratinjau dan rencana tetap
    - [x] Biaya dan pembekuan atomik (AC-3, AC-4)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document
