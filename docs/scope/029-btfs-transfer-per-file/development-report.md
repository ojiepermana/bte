# 029 · Pengembangan lokal

Leader Astra 6.3 menulis rancangan, kode dan uji. Architect Astra memeriksa kontrak. Developer Sol 6.2 high memverifikasi probe awal tanpa perubahan. Setelah masukan Developer, Leader menambahkan kasus Salin lewat QualificationStore 022, penggantian saat retensi, tujuan hilang, pembatalan awal dan pemeriksaan manifest.

Pada 5f6bae1, `python3 -Bu tests/macos/transfer.py` keluar 0. Kontrol AppKit membekukan dua file dan 137 byte menjadi empat rute dan 274 byte. Proses kedua mengirim 28 byte tersisa saja. Salin menahan dua rute satu file dan menyelesaikan dua rute saudaranya. Pengujian memakai endpoint disk sintetis dan adapter 022 privat. Pengujian SFTP dan MinIO jaringan terpisah memakai source_network.py dari 023. Produksi tetap nonaktif. Klaim baca Salin dipertahankan sampai pelepasan eksplisit sesuai 023.

Perbaikan 67bbd60 mengubah retensi ke milidetik dengan pemeriksaan luapan dan menambahkan pelepasan eksplisit komitmen Salin tunggal. Transfer, source, reservations dan source_network keluar 0 setelah perbaikan. Pengujian memeriksa batas waktu satu jam dari panel, pembukaan kembali jurnal, perlindungan pembaca lain dan keberhasilan menerima Pindahkan sesudah pelepasan terakhir.

Perbaikan 28931f9 menyiapkan jurnal lalu mengikat klaim dalam satu transaksi SQLite. Developer baru Sol 6.2 high meninjau perubahan. Leader menjalankan transfer.py, source.py dan reservations.py dengan hasil 0. Setelah SIGKILL, registrasi eksklusif untuk kedua file dan persetujuan baru berhasil. Keputusan sumber satu file tidak mengubah file saudara.

## Integrasi 48bf348

Leader Astra 6.3 medium menerapkan diff terpilih dari 462b057..2752a5b di atas 04840d4. Developer baru Sol 6.2 high memeriksa kecocokan berkas, indeks dan nomor spesifikasi. Tidak ada perubahan kode terhadap arsip. Indeks mempertahankan 037. Leader dan Developer menjalankan `python3 -Bu tests/macos/transfer.py` dengan probe BTE gabungan. Hasil lokal TF07, TF10, TF11, TF13 dan TF18 lulus. Source, reservations dan source_network juga keluar 0. Tidak ada aktivasi produksi.
