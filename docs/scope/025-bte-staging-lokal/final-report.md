# 025 · Handoff integrasi pada main

**Dua fitur lokal selesai.** [Tes gabungan](test-report.md) membuktikan perhitungan ruang dan pemulihan dua tahap dengan eksekutor 052 serta adapter P2 053 tetap berfungsi. P0 mencapai 39/81, P1 0/24 dan P2 1/13, total 40/118. Tidak ada aktivasi produksi atau kualifikasi baru atas perangkat dan layanan eksternal. Gerbang 015, 018 dan 020 tetap terbuka. Integrasi produk BTFS mengikuti 027.

## Pemetaan commit

Basis 12e5d4ddca64c9d1310c32752f082e997c2a44fb. [Pemulihan checkpoint](resume-report.md) mencatat arsip 4f2a84e5155146046dc522c9d7821e742fadda51 dan asal diff 8e349c528a6571cfeb0dd0d44ba208049e50ad4b. Riwayat awal di bawah berlaku pada arsip. Trailer Archive-Head mengikat setiap commit integrasi ke arsip tersebut.

| Asal | Integrasi | Hasil |
|---|---|---|
| 7678d97, dokumen 4312ea9 dan 5bfd31b, e0e9ee1, ac8b43c, 4f2a84e | 13c15e6 | [Spesifikasi 0013](../../specs/bte/0013-staging-lokal.md), indeks gabungan, changelog, arsip laporan dan catatan pemulihan |
| Kode 4312ea9 dan 5bfd31b | 901d9bb | [Pengembangan](development-report.md#integrasi-pada-12e5d4d), sembilan berkas kode dan tes identik, satu penyesuaian probe untuk mempertahankan executor bersama stage |
| Tinjauan integrasi | 52b4003 | [Review independen](review-report.md#tinjauan-independen-integrasi-pada-901d9bb) atas 21 berkas, disetujui tanpa temuan baru |
| Tes dan penyerahan | Commit laporan ini | [Bukti pada revisi yang disetujui](test-report.md). SHA tersedia melalui git log -1 --format=%H -- docs/scope/025-bte-staging-lokal/final-report.md |

Leader Astra mengadopsi keputusan yang sudah dicentang. Metadata host mengonfirmasi verifikator pengembangan Astra 6.3 high, reviewer Sol 6.2 high dan tester Sol 6.2 medium dalam tiga subagent baru. Sidik gabungan pengembangan, review dan tes adalah cb05659278369bf822b5108da327e6bddde47ef0147924f0e92c40fdb3b8d705. Hanya laporan berubah setelah 901d9bb.

Graphify . --update memeriksa cache, mengekstrak dokumen yang belum sesuai dan membaca AST sebelum tiap commit. Hook eksplisit memeriksa tree indeks sebelum commit. Sebanyak 32 berkas lama tidak menghasilkan simbol AST. Pemeriksaan Git mencakup seluruh diff.

Direktori privat dan bukti terminal perlu dipertahankan. File .pending tanpa bukti kepemilikan dapat tertinggal jika proses mati sebelum niat tersimpan. Untuk mundur, hentikan pemanggilan koordinator tanpa menghapus sumber, staging atau jurnal yang diperlukan untuk rekonsiliasi. Pengawas menangani verifikasi remote dan push biasa ke main. Sesi ini tidak melakukan push, PR, merge atau rilis.

---

## Arsip 025 · Staging lokal BTE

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
