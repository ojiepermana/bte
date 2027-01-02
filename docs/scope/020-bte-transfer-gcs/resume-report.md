# 020 · Integrasi pada main setelah 023 dan 038

Basis arsip 0dc2b69c1731bb9423b8895b0c9c5325c756f152 sampai 743607d62ca8e7258b93706286c95599d878ca14. Tujuan main f5655c26d881481648e1bcc1570e20c7e9a002e5 dalam keadaan bersih, tanpa gitlink. Hanya direktori integrasi baru yang memegang kepemilikan. Snapshot dan jurnal arsip dipindahkan sebagai salinan berpasangan sesudah verifikasi checksum, release urutan 46 dan nol pekerja aktif. Arsip tetap baca saja. Riwayat satu siklus perbaikan dan dua temuan terselesaikan dipertahankan.

* ba6ee21 memuat rancangan yang telah dicentang. Pakai [0010](../../specs/bte/0010-transfer-gcs.md) dengan isi yang sama. 0008 dan 0009 milik 023 dan 038. Penunjuk lokal yang diabaikan Git mempertahankan referensi lama dalam jurnal. Hanya baris 020, daftar pekerjaan aktif dan jumlah planned (70 menjadi 69) yang berubah pada indeks. Progres tetap 0/1.
* 9673575 dan 06cac7c memuat implementasi dan perbaikan sesi kosong. Pertahankan cabang source milik 023 saat menyisipkan cabang gcs ke probe. Bandingkan berkas lain dengan blob arsip.
* 3c250a5, 5f6d6e3, 86a2d69 dan 743607d memuat hasil pengembangan, review, tes dan serah terima arsip. Pertahankan bukti itu sebagai riwayat. [Laporan akhir](final-report.md) memetakan SHA baru.

Gate pengembangan, review independen dan tes harus memakai sumber gabungan. Langkah berikutnya saat pemulihan ialah memverifikasi probe, adapter, kendali, keputusan sumber, kedua aplikasi dan regresi lokal. [Kualifikasi GCS per AC](../020-bte-transfer-gcs.md#pengembangan-lokal-dan-kualifikasi-akhir) tetap terbuka. Pengawas menangani publikasi setelah serah terima.
