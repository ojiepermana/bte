# 0006. Transfer per file BTFS

**Status** In Progress · [029](../../scope/029-btfs-transfer-per-file.md)

## Keputusan dan urutan

Gunakan host kualifikasi AppKit [0005](0005-lokasi-dan-objek.md) dan kontrak [hasil BTFS](../../btfs.md#6-hasil-transfer-antrean-dan-object-storage). Satu worker serial mengikat satu inventaris yang disetujui ke tujuan wajib dan nama akhir. Pisahkan bukti tujuan dari keputusan sumber [023](../../scope/023-bte-keputusan-sumber.md). Satu keberhasilan tidak pernah mewakili folder. Gunakan jurnal privat per revisi dan reservasi bersama. Jangan simpan sesi atau rahasia. Hanya adapter kualifikasi, tanpa aktivasi produksi.

1. AC1, TF07, TF11, TF18. Pilih file dan folder bertumpuk, bekukan daftar lengkap, hitung file dan byte unik serta byte semua rute. Tolak benturan nama dan luapan. Periksa revisi, izin, identitas serta kapasitas lagi saat bekerja. Buktikan satu salinan nyata, lalu dua tujuan. Putus S3 pada 72 persen setelah SFTP selesai. Tampilkan 1 dari 2 dan lanjutkan hanya bagian S3 yang kurang sesudah restart.
2. AC2, TF10, TF13, TF18. Catat niat sebelum publikasi. Setelah respons hilang, hanya Periksa hasil boleh mencari bukti operasi, isi dan versi. Uji AWS, MinIO, R2 dan generasi GCS basi. Tanpa bukti yang cocok tahan pengiriman ulang dan penghapusan. Salin menjadi bawaan. Pindahkan dan retensi memerlukan koordinasi eksklusif. Gunakan keputusan BTE sesudah tujuan terakhir terbukti, termasuk pemeriksaan ulang reservasi dan revisi. Uji pembatalan retensi, kegagalan hapus lalu coba lagi tanpa transfer, penggantian sumber dan veto mutasi. Hapus manual tetap terpisah.

Uji AppKit dan pemulihan dengan data sintetis privat. Ulangi uji adapter loopback, regresi workspace dan dua salinan HEAD. Gerbang lokal memakai bukti 022 dan 023. Kualifikasi akun resmi, perangkat dan endpoint luar tetap terbuka. Tidak ada migrasi basis data produk. Untuk mundur, hentikan worker kualifikasi, pertahankan jurnal serta reservasi yang belum selesai dan gunakan build sebelumnya.
