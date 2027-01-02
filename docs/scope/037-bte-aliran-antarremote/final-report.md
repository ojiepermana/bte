# 037 · Aliran antarremote

## Integrasi pada main

**AC1 sampai AC4 lulus lokal.** Basis 462b057cdfe832106c511ea7a144082276c5291f, kode b3fb440b48334df9c59327c494c69bcf923efa0d dan pengujian pada 407ef69022bda9777dddf94c0fe6419579b3ea31. Commit sesudah kode hanya mengubah dokumentasi. Lihat [serah terima](resume-report.md), [review](review-report.md) dan [uji](test-report.md).

| Asal | Integrasi |
|---|---|
| 7a53ad8 dan dokumen 8d0d10e | b712fea memindahkan spesifikasi ke 0015 dan menyelaraskan progres dengan main |
| 0aee3ba, b7510f5 dan 527ec80 | b3fb440 memuat ketiga berkas Blood yang identik dengan arsip |
| Review gabungan | 407ef69 menambahkan bukti pada matriks BTE-022 dan mempertahankan 042 |

Leader Astra mengadopsi desain yang telah disetujui. Subagent baru mengerjakan integrasi, review independen dan pengujian. Tidak ada perubahan host atau aktivasi produksi. Kualifikasi layanan terkait tetap terbuka. Pengawas menangani push.

## Riwayat arsip 8d0d10e

**Lulus lokal** untuk BTE-022, AC1 sampai AC4. Dibandingkan dengan main 4fede55c78a8a3c053104569ea6f3d72a0f7a50c, sumber yang disetujui dan diuji adalah 527ec8072c06a4045a47a9a56fcbb045c0c299cf. Commit penutup hanya memperbarui dokumentasi.

Satu blok maksimum 16 MiB menahan pembacaan saat tujuan macet. Penerima mengakui awalan data secara berurutan. Setiap putus membatalkan bukti sebelumnya. Lanjut memerlukan dua posisi yang sama dan masih sah. Saat bukti gagal, worker dapat meminta persetujuan untuk staging atau mulai baru.

| Commit lokal | Tahap dan hasil |
|---|---|
| 7a53ad8 | Desain oleh Leader Astra setelah inspeksi subagent. [Spec 0015](../../specs/bte/0015-aliran-antarremote.md) |
| 0aee3ba | Tugas stream oleh Sol. Pratinjau di contract.blood, aliran di relay.blood dan uji di relay_tests.blood dalam packages/bte. [Pengembangan](development-report.md) |
| b7510f5 | Sol memperbaiki BUG-001 di relay dan uji putus berulang. [Review](review-report.md) |
| 527ec80 | Sol menutup BUG-002 di uji pembukaan dan pemulihan. Astra menyetujui hasil dan tester Sol meluluskan [uji lokal](test-report.md). |

Workflow subagent disetujui dengan Leader Astra. Implementasi dilakukan sebagai tugas terkoordinasi. Dua putaran perbaikan selesai. Pemeriksaan Graphify memakai cache lokal dan hook untuk tree yang di-stage.

## Batas penggunaan

Aplikasi harus aktif. Worker tepercaya mengatur kredit, jurnal, hak dan bukti adapter. Pengujian inti menggunakan dua ujung sintetis. Belum ada aktivasi produksi, pengujian layanan nyata atau perubahan BTFS. Kualifikasi eksternal milik adapter tetap terbuka. Pilihan pengguna di BTFS mengikuti 042.

Untuk mundur, hentikan pemilihan Streaming. Pertahankan sesi tertahan sampai rekonsiliasi dan minta persetujuan sebelum merencanakan ulang. Tidak ada migrasi. Penyerahan lokal kepada pengawas tanpa push, merge atau PR.
