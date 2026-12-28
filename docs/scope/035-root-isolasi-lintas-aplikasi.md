# 035 · Isolasi lintas aplikasi

**Pemilik** root · **Fase** Validasi · **Prioritas** P0 · **Platform** macOS Apple Silicon · **Status** planned

**Bobot** L karena dua versi dan gangguan bersamaan dapat memengaruhi bukti atau file yang sama.

[Indeks dan progres](index.md) · [BTE](../bte.md) · [BDSM](../bdsm.md) · [BTFS](../btfs.md)

Tim rilis dapat menilai isolasi kedua aplikasi dan promosi BTE. Kedua kandidat hanya dibutuhkan untuk uji bersama. Saat digunakan, setiap aplikasi berjalan dan dirilis secara mandiri.

**Tanggung jawab** Validasi integrasi BTE-001 dan BTE-017, termasuk BDSM-001 dan BTFS-001.

**Batas bersama** BTE-001, BTE-017, BTE-019. Bukti lintas paket saja.

**Uji terkait** B05, TF01, TF13

**Prasyarat** [033 Rilis macOS BDSM](033-bdsm-rilis-macos-bdsm.md), [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md). Khusus untuk uji ini, cukup tersedia dua kandidat yang bisa dipasang dari fitur pertama tiap scope. Bukti lain boleh menyusul. Tidak perlu menunggu seluruh P0 lulus atau dua rilis final.

**Paralel dan hambatan** Urutan pemasangan dan kombinasi versi dapat diuji terpisah. Kegagalan kontrak bersama menahan promosi BTE. Kegagalan adapter terisolasi menahan produk yang mewajibkannya.

## At a glance

| # | Feature | Phase | Status |
|---|---|---|---|
| 1 | Isolasi instalasi dua arah | Validasi | planned |
| 2 | Benturan reservasi BDSM dan BTFS | Validasi | planned |
| 3 | Kompatibilitas perubahan BTE | Validasi | planned |

## Validasi

### 1. Isolasi instalasi dua arah · planned

Lengkapi B05, TF01 dan penerimaan lintas produk BDSM dengan satu aplikasi saja, kedua urutan pemasangan, pembaruan beda versi serta pelepasan bergantian.

**Done when:** Setelah salah satu aplikasi dihapus, worker, konfigurasi, Keychain, antrean, SQLite 3, hasil dan transfer aplikasi tersisa tetap berfungsi. Reservasi pihak lain tetap ada. Tidak ada akses ke database saudara atau kewajiban memperbarui bersama.

- [ ] Kembangkan: `/develop Isolasi instalasi dua arah`

### 2. Benturan reservasi BDSM dan BTFS · planned

Uji TF13 saat BDSM masih memerlukan file parsial, jeda, celah antara publikasi dan evaluasi, transfer atau retensi. Ulangi setelah crash dan pemulihan cadangan.

**Done when:** BTFS menahan pindah, timpa, rename dan hapus serta menawarkan tunggu atau Salin aman. Pelepasan sah memerlukan pemeriksaan ulang. Versi tak cocok hanya menahan mutasi terkait. Dua permintaan pembersihan bersamaan menghapus paling banyak satu revisi sah dan tidak menyentuh pengganti.

- [ ] Kembangkan: `/develop Benturan reservasi BDSM dan BTFS`

### 3. Kompatibilitas perubahan BTE · planned

Uji kedua konsumen pada setiap perubahan BTE, termasuk kandidat bersama rilis sebelumnya dari produk lain jika tersedia. Bedakan versi SemVer BTE, BDSM dan BTFS.

**Done when:** Bukti memuat versi OS, toolchain, BTE, adapter, native, IPC, skema dan reservasi, jumlah objek, byte ulang dan pemulihan. Perubahan cakupan P0 memerlukan persetujuan produk. Paket dan skema kompatibel dapat dipulihkan lalu direkonsiliasi.

- [ ] Kembangkan: `/develop Kompatibilitas perubahan BTE`
