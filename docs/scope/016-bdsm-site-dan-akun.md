# 016 · Site dan akun

**Pemilik** bdsm · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** M karena identitas akun dan file harus bertahan saat akses diperbarui.

[Indeks dan progres](index.md) · [BDSM](../bdsm.md) · [BTE](../bte.md)

Pengguna dapat memilih file dari akun Site yang sah dan memulihkan unduhan. Dropbox adalah sasaran P0 untuk sumber. Hak tulis ke Dropbox menunggu P1.

**ID utama** BDSM-008

**Kontrak BTE yang dipakai** BTE-002, BTE-017, BTE-019

**Uji terkait** AT04, AT05, AT06, AT18

**Prasyarat** [013 Segmen dan pemulihan](013-bdsm-segmen-dan-pemulihan.md). Validasi HTTP membatasi pemakaian tautan dan rentang baru saat sesi berakhir.

**Paralel dan hambatan** Adapter tujuan dapat maju paralel. Ketiadaan izin resmi atau ketidakcocokan identitas menahan file terdampak.

**Bukti pengembangan** [Verifikasi lokal](016-bdsm-site-dan-akun/development-report.md) · [Kode host](../../apps/bdsm/site.inc) · [Uji sintetis](../../tests/macos/site.py). Status implementasi dan kualifikasi dicatat terpisah. Kedua fitur masih menunggu Dropbox resmi.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Site Manager multiakun | Akses | in-progress |
| 2 | Pemulihan Dropbox pada 78 GB | Akses | in-progress |

## Akses

### 1. Site Manager multiakun · in-progress

Bedakan domain, integrasi resmi, ikon dan akun. Pilih satu atau banyak file Dropbox melalui akses resmi, browser sistem dan OAuth dengan PKCE.

**Done when:** Dua akun satu domain tetap terpisah. Sepuluh pekerjaan pada satu akun meminta satu autentikasi ulang dengan validasi tiap file. Putus akun membersihkan akses, menawarkan pencabutan, mempertahankan file dan menunggu akun yang sama.

- [x] Rancang (spec): `/architect Site Manager multiakun` · [0005](../specs/bdsm/0005-site-dropbox.md)
- [ ] /develop Site Manager multiakun
    - [ ] Akun dan pilihan resmi (AC-1)
    - [ ] Pemulihan bersama dan putus (AC-2)
- [ ] /check verify
- [ ] /test
- [ ] /check review
- [ ] /document

### 2. Pemulihan Dropbox pada 78 GB · in-progress

Tautan kedaluwarsa boleh diperbarui dalam izin semula. Periksa ID, revisi, representasi dan rentang setiap file.

**Done when:** Pada 78 GB persisten dari 100 GB, hanya 22 GB diambil bila akun, revisi dan rentang sah. Hash Dropbox cocok. Perubahan revisi walau nama dan ukuran sama mempertahankan parsial tanpa transfer. AT04 lengkap juga memerlukan aturan berizin.

- [ ] Kembangkan: `/develop Pemulihan Dropbox pada 78 GB`

## Gate pengembangan lokal

Implementasi boleh dipakai untuk pengembangan hilir setelah verifikasi lokal, review independen dan uji lokal. Produksi tetap terkunci dan kedua fitur tetap 0/2 sampai kualifikasi resmi. [Bukti pengembangan](016-bdsm-site-dan-akun/development-report.md).

| AC | Uji lokal | Kualifikasi akhir yang masih wajib |
|---|---|---|
| 1 | Panel native, PKCE sintetis, dua akun, pemilihan berkas | Daftarkan aplikasi baca di Dropbox uji dan callback sesuai 0005, gunakan browser sistem dengan dua akun sintetis. Periksa daftar, pilihan tunggal dan jamak serta pemisahan akun. |
| 2 | Satu login dan sepuluh pemeriksaan, putus aktif, penolakan refresh, profil dan diagnostik | Pada Mac uji terisolasi dengan Keychain uji dan akun resmi, kedaluwarsakan izin sepuluh pekerjaan, periksa satu login, putus dan cabut. Pastikan tidak ada akses tersisa setelah restart atau rahasia dalam ekspor. |
| 3 | Worker asli, parsial sparse 78 GB, hitung rentang dan hash 100 GB | Dengan kuota uji yang tersedia tanpa biaya, unduh objek sintetis resmi sampai 78 GB persisten, hentikan worker dan kedaluwarsakan akses. Setelah restart pastikan tepat 22 GB dan hash resmi cocok. |
| 4 | Revisi berbeda, gangguan dan respons salah mempertahankan bagian | Ganti revisi objek resmi tanpa mengubah nama atau ukuran. Pastikan nol permintaan isi, parsial tetap dan pilihan versi terpisah tersedia. |

Kualifikasi memakai build khusus pengujian dan profil terisolasi. Uji lokal tidak membuktikan kebijakan layanan, persetujuan aplikasi, perilaku OAuth Dropbox atau hak pencabutan layanan.
