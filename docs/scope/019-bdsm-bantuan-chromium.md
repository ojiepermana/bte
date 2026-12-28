# 019 · Bantuan Chromium

**Pemilik** bdsm · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** M karena kepemilikan unduhan harus jelas saat browser dan worker aktif.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat menyerahkan tautan dari Chromium atau melanjutkan secara manual. Hanya paket BDSM membawa host Native Messaging. Browser lain menunggu P1.

**ID utama** BDSM-009

**Kontrak BTE yang dipakai** BTE-001, BTE-019

**Uji terkait** B05, AT06, AT07, AT18

**Prasyarat** [013 Segmen dan pemulihan](013-bdsm-segmen-dan-pemulihan.md), [016 Site dan akun](016-bdsm-site-dan-akun.md). Pemulihan HTTP dan identitas Site diperlukan untuk mencocokkan pekerjaan serta versi file.

**Paralel dan hambatan** Profil tujuan dapat maju sendiri. Akses yang hanya ada di browser tetap di browser.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Serah terima Chromium yang pasti | Akses | planned |
| 2 | Bantuan browser tanpa API | Akses | planned |

## Akses

### 1. Serah terima Chromium yang pasti · planned · needs a decision

Pengambilalihan global mati secara bawaan. Terima hanya metadata minimum atas tindakan pengguna dari ekstensi yang sah.

**Done when:** ID ekstensi, pengguna OS, versi, bentuk dan ukuran pesan diperiksa. Kandidat ambigu meminta pilihan. Pesan ulang diterima sekali. Host hilang tidak menghentikan browser. Browser baru boleh berhenti setelah akses dan penerimaan persisten terbukti serta status selesai diperiksa.

- [ ] Rancang (spec): `/architect Serah terima Chromium yang pasti`

### 2. Bantuan browser tanpa API · planned

Tawarkan buka halaman sumber, perbarui tautan atau masukan manual. Pengguna menyelesaikan MFA sendiri.

**Done when:** Browser tertutup hanya menahan file terkait. Tautan mandiri ditinjau ulang sebelum lanjut. Cookie, token dan isi privat tetap di browser. Pesan tidak bisa memilih tujuan, mengubah aturan atau meminta hapus.

- [ ] Kembangkan: `/develop Bantuan browser tanpa API`
