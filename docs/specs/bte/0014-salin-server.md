# 0014. Salin di server

**Date**: 2027-01-02
**Status**: In Progress

## Keputusan dan rencana

BTE-021 memakai kontrak 0007 dan 0010. Mulai dengan satu rewrite GCS dan periksa metadata tujuan, lalu uji putus dan lanjut. Terapkan batas yang sama pada S3. Blood memutuskan kelayakan dan langkah dari bukti tanpa menerima nama, token atau SDK. Adapter Swift memegang HTTP dan jurnal privat per operasi. Probe terpisah memakai fixture loopback. Tidak ada perubahan skema produk. Untuk membatalkan peluncuran, tahan pekerjaan dan simpan jurnal untuk rekonsiliasi. Jangan hapus sumber atau sesi yang belum jelas.

## Kriteria lokal dan uji

* AC1. Satu profil teruji, akun, origin, bucket dan prefiks sama, dua nama berbeda secara byte. Minta izin salin, baca metadata, tulis bersyarat dan lanjut yang masih berlaku. Tolak sebelum efek bila kemampuan, revisi atau izin hilang. Tanpa SFTP, salin lintas profil, staging, baca balik atau penghapusan. Jalur lokal butuh persetujuan baru.
* AC2. [GCS rewrite](https://cloud.google.com/storage/docs/json_api/v1/objects/rewrite) mengunci generasi sumber dan tujuan kosong pada setiap POST. Simpan token privat, batasi progres dan tolak siklus. Lanjut hanya dari respons sah setelah pemeriksaan ulang. Cocokkan generasi hasil, ukuran dan CRC32C penuh.
* AC3. [S3 UploadPartCopy](https://docs.aws.amazon.com/AmazonS3/latest/API/API_UploadPartCopy.html) khusus sumber berversi yang muat satu bagian dengan CRC32C penuh. Kunci versionId dan ETag, lalu [selesaikan](https://docs.aws.amazon.com/AmazonS3/latest/API/API_CompleteMultipartUpload.html) dengan If-None-Match *. CopyObject tanpa bukti perlindungan tujuan tidak ditawarkan. Periksa versi dan checksum penuh. Tolak XML galat dalam 200.
* AC4. Simpan niat atomik sebelum efek. Sesudah putus, periksa tujuan sebelum menulis. Adopsi hanya hasil yang terikat operasi, rute, revisi sumber dan bukti akhir. Setelah kemungkinan publikasi, ketiadaan hasil menahan pekerjaan. Jangan ulangi efek ambigu. Uji restart, balapan nama, bukti keliru, pembatalan dan penolakan izin. Hitung byte isi melalui laptop dan jumlah publikasi pada fixture privat.

## Kualifikasi terbuka

AC5 memerlukan akun uji terpisah pada layanan nyata. Buktikan setiap kombinasi izin, kondisi, batas ukuran, versi, biaya, token, kegagalan jaringan dan pemulihan di sana sebelum ditawarkan. Jangan menyalin hasil antar layanan. Aktivasi BTFS milik 040.
