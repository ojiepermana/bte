# 025 · Staging lokal BTE

**Dua fitur selesai.** Koordinator lokal memenuhi AC1 sampai AC5 pada macOS Apple Silicon. P0 menjadi 39/81 fitur. Integrasi antarpanel BTFS tetap di 027. Kualifikasi server dan perangkat 015, layanan AWS dan R2 pada 018 serta GCS resmi pada 020 tetap terbuka. Kedua aplikasi tetap tanpa aktivasi produksi untuk rute ini.

## Hasil

* [Biaya dan reservasi](../../../packages/bte/staging.blood) menghitung satu pembacaan per grup yang boleh berbagi dan satu pengiriman per tujuan. Untuk 100 GB dalam 12 file dengan satu slot dan margin 2 GB, diperlukan puncak 20 GB. Dengan ruang 15 GB, penerimaan ditahan sebelum GET media.
* [Koordinator](../../../shared/macos/Staging.swift) dan [adapter referensi](../../../providers/gcs/staging/GCSStage.swift) memeriksa hak, revisi, volume dan seluruh isi lokal. Setelah SIGKILL, satu GET media cukup untuk PUT di posisi 0 dan 8.388.608. Balasan akhir hilang tidak menggandakan versi atau mengulang tujuan yang telah selesai. Hanya bukti publikasi per tujuan yang mengizinkan pembersihan.
* [Pengujian](test-report.md) mencakup delapan skenario staging, 51 tes inti, 57 tes workspace tanpa cache, dua klon, restart kedua host dan regresi adapter. Percobaan APFS dan salinan lokal yang melewati batas waktu serta PATH WebDAV yang kurang lengkap berhasil saat diulang. Bukti transfer GCS memakai origin loopback terpisah, dengan profil sintetis dan port dinamis.

## Riwayat dan gate

Repositori bte pada main dari 8e349c528a6571cfeb0dd0d44ba208049e50ad4b. Leader Astra 6.3 mengoordinasikan subagent baru. Metadata Codex mengonfirmasi model dan tingkat penalaran. Gate pengembangan, review dan tes memakai sidik sumber 61b3445217973fefa8f1a40f45c0f31370171f7529da53b1046769f14a1456b5. Kode terakhir pada 5bfd31b. Setelahnya hanya laporan dan sinkronisasi dokumentasi.

| Commit | Tugas dan bukti |
|---|---|
| 7678d97 | design, Leader menulis [0013](../../specs/bte/0013-staging-lokal.md) setelah [pemeriksaan kontrak](architecture-report.md) oleh Astra xhigh |
| 4312ea9 | staging, Astra high mengerjakan inti, probe, Swift, pengikat GCS dan tes sebagai [tugas terkoordinasi](development-report.md) |
| 5bfd31b | staging, review Sol high meminta perubahan. Astra high memperbaiki [BUG-001](bugs/BUG-001.md) dan riwayat terminal serta memperluas tes |
| e0e9ee1 | staging, [review independen kedua](review-report.md) oleh Sol high menyetujui dan menutup kedua temuan |
| ac8b43c | staging, [tes akhir](test-report.md) oleh Sol medium dan Leader pada e0e9ee1 |
| Commit laporan ini | Status scope, spesifikasi, indeks, changelog dan serah terima. Temukan SHA dengan git log -1 --format=%H -- docs/scope/025-bte-staging-lokal/final-report.md |

Setiap commit melalui Graphify . --update, cache semantik, git hook run pre-commit dan pencocokan .staged-tree dengan git write-tree. Hook sempat menahan commit pengembangan karena cache tidak lengkap. Setelah pemulihan seluruh dokumen lolos pemeriksaan cache. Sebanyak 32 berkas lama tidak menghasilkan simbol AST. Review memakai diff Git lengkap.

## Batas dan pemulihan

Koordinator referensi menserialkan operasi per direktori privat pada satu volume. SIGKILL sebelum niat persisten dapat menyisakan file kosong .pending bernama acak. Pemulihan menggunakan nama baru dan membiarkan file tanpa bukti kepemilikan. Bukti terminal per pemilik tetap dibutuhkan untuk pengulangan aman. Untuk mundur, hentikan pemanggilan koordinator dan pertahankan sumber, bukti, jurnal penulis serta staging sampai setiap efek dapat direkonsiliasi. Tidak ada migrasi produk.

Tidak ada push, PR, merge atau rilis dari sesi ini. Pengawas memverifikasi remote dan menangani push biasa ke main setelah serah terima.
