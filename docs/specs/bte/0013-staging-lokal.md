# 0013. Staging lokal per revisi

**Date**: 2027-01-02
**Status**: Accepted

## Summary

Satu salinan privat lengkap melayani beberapa tujuan dengan hak identik. Setelah koneksi putus, worker dapat melanjutkan unggahan tanpa mengunduh isi lagi.

## Context

[025](../../scope/025-bte-staging-lokal.md) memperluas BTE-018. Pratinjau per tujuan lama tidak mengetahui penghuni volume lain. Jurnal provider hanya mengenal satu sisi transfer. BTFS akan memakai hasil agregat pada 027.

## Requirements

* AC1. Untuk 12 file berjumlah 100 GB, maksimum 18 GB, satu slot dan margin 2 GB, laporkan 100 GB masuk, 100 GB keluar dan puncak 20 GB. Dengan 15 GB bebas tahan sebelum menulis. Periksa beberapa slot, beberapa tujuan, hak berbeda dan biaya verifikasi.
* AC2. Terima per file di bawah kunci bersama setelah memeriksa ulang volume, hak dan kapasitas. Dua proses tidak boleh memakai janji ruang yang sama. Ukuran tak diketahui tetap terlihat sebagai tak diketahui. Wajib ada batas positif yang disetujui dan dicadangkan. Jangan tulis melebihi batas.
* AC3. Setelah proses berhenti di tengah unggahan, periksa ulang bukti baca dan lanjutkan hanya tujuan tertunda dari posisi yang diakui server. Ukur pembacaan media, byte awal dan jumlah publikasi. Uji balasan akhir hilang.
* AC4. Tahan perubahan revisi, pencabutan izin, isi staging rusak walau ukuran sama, penggantian file, volume salah dan posisi mustahil. Jangan unggah dari salinan parsial.
* AC5. Bersihkan hanya salinan milik pekerjaan yang telah bebas dari semua kebutuhan pemulihan. Uji dua tujuan, efek ambigu, pengulangan dan file asing. Pertahankan sumber asli.

## Options considered

Penjumlahan pratinjau lama menggandakan biaya baca serta ruang. Menyatukan jurnal protokol memerlukan migrasi dan berisiko menyamakan offset GCS dengan nomor bagian S3. Streaming dan copy server tetap di P1.

## Decision

Tambahkan kebijakan agregat murni di Blood serta koordinator referensi macOS dengan penyimpanan privat tersendiri. Host mengikat pembaca dan penulis ke adapter. Gunakan dua origin GCS loopback sebagai bukti lintas proses dengan generasi kuat. Kontrak penulis membiarkan adapter memeriksa offset atau bagian. **Implementation skills** tidak ada tambahan.

## Rationale

Ruang bebas sudah memperhitungkan byte di disk. Hanya alokasi terukur yang boleh mengurangi janji ruang. Bukti isi staging tidak membuktikan publikasi di tujuan.

## Feature design

1. Host membekukan identitas sumber termasuk akun, objek, revisi, cakupan izin dan daftar tujuan unik. Gabungkan hanya sumber identik yang diizinkan berbagi. Hitung satu masuk per grup, satu keluar per tujuan dan tampilkan terpisah baca ulang sumber serta baca balik tiap tujuan. Tolak luapan dan bukti bertentangan. Gunakan batas sebagai estimasi maksimum bila perlu.
2. Puncak volume mencakup penghuni yang masih dibutuhkan, grup baru terbesar sebanyak slot yang tersedia dan satu margin. Bandingkan ruang bebas aktual dengan sisa klaim ditambah margin. Contohnya 18 GB dengan 6 GB teralokasi memerlukan tambahan 14 GB termasuk margin 2 GB. Jangan mengreditkan lubang file atau menghitung penghuni dua kali. Catat klaim tahan restart sebelum membaca. Gagal tulis atau ruang menyusut menahan kemajuan.
3. Gunakan satu tempat privat per volume dengan penguncian lintas proses. Catat pemilik, identitas volume dan file, format, ikatan rute, batas, ukuran akhir dan sidik kuat seluruh isi secara atomik. Pastikan isi tahan restart sebelum menandai siap. Tahap baca yang belum lengkap boleh diulang secara aman. Validasi ulang metadata dan hak melalui adapter serta seluruh isi lokal sebelum tiap unggah. Sumber tanpa bukti stabil tertahan.
4. Pertahankan jurnal penulis per tujuan termasuk niat dan bukti publikasi. Lanjutkan melalui rekonsiliasi adapter. Jangan mengulang tujuan berhasil. Tahan pembersihan selama ada pembaca, tujuan belum terbukti atau status tidak pasti. Periksa kembali pemilik dan identitas di bawah kunci. Tolak tautan dan pengganti. Tidak ada hak menghapus sumber.

## Build plan

1. Buktikan satu file sintetis dari GET ke staging dan PUT dengan dua endpoint privat. Periksa isi dan hitung efek (AC3).
2. Perluas ke biaya, reservasi bersamaan, ukuran terbatas, file kosong dan luapan (AC1, AC2).
3. Uji restart proses, perubahan bukti, banyak tujuan dan pembersihan (AC3 sampai AC5). Jalankan regresi workspace, provider dan jurnal. Pisahkan bukti loopback dari kualifikasi provider.

## Migration plan

Tidak mengubah format lama. Tahan format asing. Untuk mundur hentikan pemanggilan koordinator, simpan jurnal dan staging sampai semua efek direkonsiliasi.

## Consequences

Pemeriksaan seluruh isi membutuhkan baca disk tiap pemulihan. Satu penulis per ruang privat dapat membatasi paralelisme.

## Follow-up

Kualifikasi provider mengikuti 015, 018 dan 020. Tidak ada aktivasi produksi, antarmuka BTFS atau perubahan profil.

## References

[BTE](../../bte.md), [TF08, TF09, TF10 dan TF18](../../btfs.md), [multipart](0007-multipart-s3.md), [GCS](0010-transfer-gcs.md).
