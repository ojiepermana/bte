# 029 · Transfer per file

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
