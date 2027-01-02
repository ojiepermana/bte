# 015 · Volume dan server file

**Pemilik** bte · **Fase** Akses · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** in-progress

**Bobot** L karena sifat volume dan kemampuan tiap protokol berbeda.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Host dapat memilih transfer langsung antara lokasi lokal dan volume atau server file. NAS terpasang dan SMB langsung memiliki prioritas terpisah. SMB langsung menunggu P1.

**Tanggung jawab** Perluasan BTE-018 untuk volume dan protokol file. Pemilik ID di [007 Salin lokal](007-bte-salin-lokal.md).

**Kontrak BTE terkait** BTE-002, BTE-003, BTE-006, BTE-010, BTE-012, BTE-014, BTE-015, BTE-017, BTE-018, BTE-019

**Konsumen** BDSM dan BTFS melalui worker terpisah di tiap aplikasi.

**Uji terkait** B03, AT08, AT13, TF06

**Prasyarat** [007 Salin lokal](007-bte-salin-lokal.md), [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md). Alur salin lokal memberi bukti isi. Kendali BTE menyediakan pembatalan, batas laju dan pemulihan.

**Paralel dan hambatan** Multipart S3 dapat disiapkan bersamaan. Identitas volume, host atau bukti revisi yang hilang menahan operasi.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Volume eksternal dan NAS terpasang | Akses | in-progress |
| 2 | Transfer FTP dan FTPS | Akses | in-progress |
| 3 | Transfer SFTP terverifikasi | Akses | in-progress |

## Akses

### 1. Volume eksternal dan NAS terpasang · in-progress

Bedakan folder biasa dari volume yang memiliki identitas, hak dan jaminan penguncian tersendiri.

**Done when:** Baca, daftar, tulis, pemeriksaan hasil dan putus sambung terbukti pada tiap profil. Volume lepas atau berubah tidak membuat folder pengganti. Identitas file dan induk diperiksa sebelum mutasi.

- [ ] Kembangkan: `/develop Volume eksternal dan NAS terpasang` · [0006](../specs/bte/0006-volume-dan-server.md)
    - [ ] Disk eksternal (AC-1)
    - [ ] NAS terpasang (AC-1)
- [ ] /check verify
- [ ] /test
- [ ] /check review
- [ ] /document

### 2. Transfer FTP dan FTPS · in-progress

Laporkan kemampuan baca dan tulis terpisah untuk mode biner. FTP membutuhkan peringatan dan izin per profil.

**Done when:** FTPS melindungi kanal kontrol dan data dengan pemeriksaan rantai serta nama host, tanpa turun ke FTP. B03 membuktikan paralelisme, batal, restart baca serta tulis sesuai kemampuan dan file di atas 4 GB tanpa callback tertinggal.

- [x] Rancang (spec): `/architect Transfer FTP dan FTPS` · [0006](../specs/bte/0006-volume-dan-server.md)
- [x] /develop Transfer FTP dan FTPS
    - [x] FTP biner dan izin (AC-2)
    - [x] Proteksi FTPS dan transfer besar (AC-3, AC-5)
- [ ] /check verify
- [ ] /test
- [ ] /check review
- [ ] /document

### 3. Transfer SFTP terverifikasi · in-progress

Pertahankan identitas host dan sumber, termasuk saat endpoint tidak menyediakan versi.

**Done when:** Perubahan host key memblokir akses. Prefiks saja tidak membuktikan revisi. Tanpa bukti kuat, tahan lanjut atau minta salinan baru. B03 mencakup file di atas 4 GB, daftar, baca, tulis, putus sambung dan batal paralel tanpa callback menggantung.

- [x] Rancang (spec): `/architect Transfer SFTP terverifikasi` · [0006](../specs/bte/0006-volume-dan-server.md)
- [x] /develop Transfer SFTP terverifikasi
    - [x] Kunci dan bukti revisi (AC-4)
    - [x] Putus sambung dan transfer besar (AC-4, AC-5)
- [ ] /check verify
- [ ] /test
- [ ] /check review
- [ ] /document

## Pengembangan lokal dan kualifikasi akhir

Gerbang lokal mencakup integrasi, review independen, regresi, pengujian citra dan layanan loopback. Sesudah lulus, scope hilir boleh memakai jalur lokal untuk pengembangan. Tidak ada aktivasi produksi atau tambahan hitungan fitur dari gerbang ini. Lihat [hasil pengembangan](015-bte-volume-dan-server-file/development-report.md), [review](015-bte-volume-dan-server-file/review-report.md) dan [uji](015-bte-volume-dan-server-file/test-report.md).

| Kriteria | Uji lokal wajib | Kualifikasi akhir |
|---|---|---|
| AC-1 | Citra APFS, penolakan volume pengganti, unggah dan unduh, lepas pasang, WebDAV terpasang | Tertunda. Operator memerlukan disk fisik dan NAS privat yang bisa ditulis, hak eksklusif dan identitas stabil. Jalankan [prosedur operator](015-bte-volume-dan-server-file/resume-report.md) pada kedua profil, lepas dan sambung pada setiap arah. Periksa isi dan larangan mutasi saat lepas. |
| AC-2 | FTP biner, izin per revisi dan restart per arah | Dapat diuji penuh secara lokal. Kemampuan setiap endpoint tetap memerlukan uji profil. |
| AC-3 | FTPS kontrol dan data, CA, nama host, tanpa fallback | Dapat diuji penuh secara lokal dengan CA sintetis. |
| AC-4 | SFTP, pergantian kunci, putus sambung dan perubahan isi | Dapat diuji penuh secara lokal dengan server dan kunci sementara. |
| AC-5 | Tiga layanan, lebih dari 4 GiB per arah, paralel, batal dan penutupan callback | Dapat diuji penuh secara lokal. B03 aplikasi dan rilis tetap terpisah. |
