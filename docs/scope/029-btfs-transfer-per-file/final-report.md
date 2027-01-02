# 029 · Transfer per file

## Integrasi pada main

**Gerbang integrasi lokal lulus. Status produk 0/2.** Kedua fitur tetap dalam kualifikasi eksternal dan produksi tetap nonaktif. [Pelanjutan](resume-report.md) mempertahankan checkpoint serta jurnal arsip urutan 48. Kedua masalah lama tetap selesai. Dua dari tiga siklus telah terpakai.

Leader Astra 6.3 medium mempertahankan gerbang arsitektur karena kedua dokumen acuan tetap sama. Developer baru Sol 6.2 high memeriksa penerapan selektif dan menjalankan probe. Reviewer independen baru Sol 6.2 high menyetujui integrasi. Tester baru Sol 6.2 medium menjalankan pengujian gabungan. Metadata Codex mengonfirmasi ketiga subagent. Sidik sumber bersama untuk pengembangan, review dan pengujian adalah `6a35c7b9c55f804a908bb36da3c00f339328131b244d20dc36035201d4d15048`.

### Pemetaan commit

Arsip baca saja `2752a5b03b7862645f79ec9aa999bb0e97779573` berasal dari `462b057cdfe832106c511ea7a144082276c5291f`. Di atas main `04840d420e640de71296d40cea576060eb2138d5`, commit `48bf348bd5e914218c6895654ad7c42612233863` memuat lima commit asal berikut.

| Commit arsip | Isi pada 48bf348 |
|---|---|
| 39225c2 | Spesifikasi BTFS 0006, status 029 dan indeks yang mempertahankan 037 |
| 5f6bae1 | Panel, worker, QualificationStore dan probe |
| 67bbd60 | Retensi milidetik dan pelepasan komitmen Salin |
| 28931f9 | Penerimaan klaim satu transaksi dan regresi crash |
| 2752a5b | Empat laporan arsip beserta riwayat review |

Lima belas berkas asal di luar indeks cocok byte demi byte pada 48bf348. Laporan pelanjutan ditambahkan. Commit berikut hanya memperbarui empat laporan. Lihat [pengembangan](development-report.md), [review](review-report.md) dan [bukti uji gabungan](test-report.md). Graphify diperbarui dengan cache dan ekstraksi semantik sebelum commit, kemudian hook memeriksa tree indeks. Verifikasi remote dan push milik pengawas.

### Batas dan pemulihan

Probe 029 memeriksa host dengan adapter disk dan QualificationStore. Layanan SFTP dan MinIO lokal diuji secara terpisah. AWS, R2, GCS dan endpoint penerapan, disk eksternal serta NAS fisik masih memerlukan kualifikasi. Untuk mundur hentikan worker kualifikasi, pertahankan jurnal dan reservasi yang belum selesai lalu gunakan build sebelumnya. Tidak ada migrasi basis data produk.

## Riwayat arsip

**Lulus gerbang lokal. Status produk 0/2.** Kedua fitur [029](../029-btfs-transfer-per-file.md) tetap dalam kualifikasi. Produksi nonaktif. Revisi kode yang diperiksa adalah `28931f9ddc875d8bcd23d92449f142f20d55759c` di atas main `462b057cdfe832106c511ea7a144082276c5291f`. Sidik sumber untuk pengembangan, review dan tes akhir adalah `d78c059c3ac33b560d64119edc27dd10cf10fcbee5f95a05aab71c3b6961d1ef`. Hanya laporan yang menyusul.

## Perubahan dan bukti

| Commit main | Pemilik dan cakupan | Pemeriksaan |
|---|---|---|
| 39225c2 | Leader Astra, tugas design. Scope, indeks dan [0006](../../specs/btfs/0006-transfer-per-file.md) | Pemetaan kontrak 022 serta 023 oleh Architect Astra |
| 5f6bae1 | Leader, tugas transfer. Panel dan worker kualifikasi di apps/btfs/transfers, QualificationStore serta probe Swift dan Python | [Pengembangan](development-report.md), TF07, TF10, TF11, TF13 dan TF18 |
| 67bbd60 | Leader, BUG-001. Retensi dan pelepasan Salin di panel, worker, shared/macos dan probe | Batas satu jam, restart dan proteksi pembaca lain |
| 28931f9 | Leader, BUG-002. Persetujuan dalam TransferWorker, SourceCleanup dan probe | Kegagalan setelah klaim pertama, SIGKILL sebelum COMMIT, rollback dan persetujuan baru |

Leader Astra 6.3 medium menulis kode sesuai placement. Subagent baru memeriksa setiap tahap. Dua siklus perbaikan dari tiga terpakai. [Review independen](review-report.md) menyetujui diff penuh setelah tiga temuan ditutup. [Pengujian](test-report.md) memisahkan simulasi host, layanan loopback dan bukti yang masih diperlukan. Graphify memakai cache prompt lokal serta ekstraksi semantik untuk dokumen berubah. Hook pre-commit dan pencocokan tree dilakukan pada setiap commit. Pemeriksaan diff Git mencakup juga berkas tanpa simbol AST.

## Penyerahan dan batas

Pengiriman multi tujuan 029 diuji dari sumber lokal terkendali. Resume di probe disk dan uji adapter jaringan SFTP serta MinIO merupakan dua pengujian terpisah. Belum ada kualifikasi endpoint luar atau perangkat fisik. Jangan aktifkan produksi sampai bukti tersebut tersedia. Untuk mundur hentikan worker kualifikasi, pertahankan jurnal dan klaim yang belum selesai, lalu gunakan build sebelumnya. Tidak ada migrasi basis data produk. Verifikasi remote dan push menjadi tugas pengawas. Sesi ini tidak menerbitkan PR atau push.
