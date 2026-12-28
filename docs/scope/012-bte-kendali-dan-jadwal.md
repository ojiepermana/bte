# 012 · Kendali dan jadwal

**Pemilik** bte · **Fase** Pemulihan · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena jeda, jadwal, retry dan publikasi dapat terjadi bersamaan.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Host dapat menjalankan antrean sesuai kebijakan sendiri dan mengulangi hanya pekerjaan yang aman. Pilihan jadwal pengguna tetap milik produk.

**ID utama** BTE-007, BTE-011, BTE-015

**Kontrak BTE terkait** BTE-004, BTE-005, BTE-008, BTE-009, BTE-010, BTE-019

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** AT15, AT17, TF12

**Prasyarat** [004 Pencatatan pekerjaan](004-bte-pencatatan-pekerjaan.md). ID pekerjaan, pemilik, versi keadaan dan checkpoint membatasi dampak perintah.

**Paralel dan hambatan** Reservasi dan UI dapat maju terpisah. Hasil belum pasti selalu menunggu rekonsiliasi sebelum retry.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Perintah berversi dan pembatalan | Pemulihan | in-progress |
| 2 | Giliran antrean dan batas arah | Pemulihan | in-progress |
| 3 | Pemulihan gangguan sementara | Pemulihan | in-progress |

## Pemulihan

### 1. Perintah berversi dan pembatalan · in-progress

Batasi mulai, jeda, lanjut, batal, retry, prioritas, verifikasi dan batal retensi menurut izin, lingkup dan keadaan.

**Done when:** Perintah ganda berdampak sekali, perintah basi mendapat status terkini dan lanjut setelah batal ditolak. Saat publikasi, permintaan batal tersimpan bersama larangan hapus sumber. Setelah restart hasil nyata diperiksa dan hanya bagian sendiri yang boleh dibersihkan.

- [x] Rancang (spec): `/architect Perintah berversi dan pembatalan` · [0005](../specs/bte/0005-kendali-dan-jadwal.md)
- [x] /develop Perintah berversi dan pembatalan
    - [x] Perintah dan versi (AC-1)
    - [x] Batal dan rekonsiliasi (AC-2)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document

### 2. Giliran antrean dan batas arah · in-progress

Terapkan batas terkecil dari aplikasi, host, tujuan dan pekerjaan. Hitung masuk dan keluar termasuk staging dan baca balik.

**Done when:** Prioritas tinggi didahulukan, urutan masuk berlaku pada prioritas sama dan pekerjaan lama tetap mendapat giliran. Setelah 72 jam offline, hanya pekerjaan sah dalam jendela berikut berjalan sekali sesuai zona serta UTC. Jeda manual bertahan.

- [x] Rancang (spec): `/architect Giliran antrean dan batas arah` · [0005](../specs/bte/0005-kendali-dan-jadwal.md)
- [x] /develop Giliran antrean dan batas arah
    - [x] Giliran dan jendela (AC-3)
    - [x] Kuota arah (AC-4)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document

### 3. Pemulihan gangguan sementara · in-progress

Bedakan menunggu syarat dengan mencoba lagi setelah kegagalan aman.

**Done when:** Maksimal lima retry otomatis dengan jeda meningkat dan variasi acak menghormati penundaan server. Pembatasan mengurangi paralelisme. Login, izin, volume, jaringan dan jadwal tidak menghabiskan kuota. Revisi berubah memerlukan rencana baru.

- [x] /develop Pemulihan gangguan sementara
    - [x] Tunggu syarat (AC-5)
    - [x] Retry aman (AC-5)
- [x] /check verify
- [ ] /test
- [x] /check review
- [ ] /document

[Kode](../../packages/bte/) · [Laporan](012-bte-kendali-dan-jadwal/final-report.md)
