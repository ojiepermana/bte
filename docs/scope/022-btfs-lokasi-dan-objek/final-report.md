# 022 · Lokasi dan objek

**Gate lokal lulus untuk serah terima kepada pengawas.** [Review independen](review-report.md) menyetujui 3e1ce29837c6284481d6e39f65f59358d8f79bc5. [Tester independen dan regresi](test-report.md) lulus pada revisi yang sama. Hanya laporan berubah sesudahnya. Tombol Balik arah dan Tukar panel telah diuji melalui empat salinan dalam satu workspace.

[Pelanjutan](resume-report.md) mempertahankan ketiga siklus sebelumnya. Pengawas menambah tiga siklus berdasarkan persetujuan umum pengguna. Empat dari enam siklus terpakai. Sidik sumber pengembangan, review dan tes adalah `231fdbac0c9674fb41313c803582aaac371e82d3dcecb697bb670bbd01b839f0`. Reviewer Terra 6.1 high dan tester Sol 6.2 medium bekerja terpisah dari penulis perubahan terakhir, Leader Astra 6.3 medium.

## Riwayat lokal

Cabang main dari 8e349c528a6571cfeb0dd0d44ba208049e50ad4b. Leader Astra menulis rancangan dan kode, dengan subagen baru untuk pemetaan arsitektur, validasi, debugging dan review. Semua commit melalui Graphify, pemeriksaan hook dan pencocokan tree indeks. Ketika fingerprint prompt berganti, hook menahan commit sampai 56 dokumen selesai diekstrak ulang. Review memakai diff lengkap karena 32 berkas tidak menghasilkan simbol AST dan ID AppKit sempat bertabrakan.

| Commit | Tahap dan cakupan |
|---|---|
| 106aaa2 | Rancangan [0005](../../specs/btfs/0005-lokasi-dan-objek.md), indeks dan status 0/2 |
| 0965a6e | [Pengembangan](development-report.md), model lokasi, operasi, AppKit, adapter dan probe |
| e638707 | Hak daftar, versi opsional, urutan dan unduh melalui panel |
| a22c75e | Unggah melalui panel |
| fc68030 | Pilihan key lengkap dan regresi benturan prefix |
| d320b8f | Checkpoint sebelum tambahan siklus, dengan temuan REVIEW-007 |
| 3e1ce29 | Kontrol arah, pilihan saat pertukaran, uji empat salinan dan catatan pelanjutan |

## Batas penyerahan

Scope 022 tetap 0/2. Host kualifikasi memakai fixture privat, server loopback dan MinIO lokal. Tidak ada aktivasi produksi. Disk eksternal, NAS fisik, layanan server file nyata, AWS, R2 dan GCS resmi masih memerlukan kualifikasi. Ulangi matriks per endpoint dan minta izin biaya baca balik. Pengawas menangani verifikasi remote dan integrasi. Sesi ini hanya menyiapkan commit lokal.

[Review](review-report.md) dan [bukti uji](test-report.md) memisahkan temuan lokal dan kualifikasi eksternal. Paket produksi tidak berubah. Tidak ada migrasi, push atau PR. Untuk mundur tutup host kualifikasi, gunakan paket terdahulu dan pertahankan jurnal yang masih perlu rekonsiliasi.
