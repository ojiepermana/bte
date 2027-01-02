# 022 · Pengembangan lokal BTFS

## Integrasi 022 pada main

Astra menerapkan selisih 8e349c528a6571cfeb0dd0d44ba208049e50ad4b sampai 7e11cad41715faf65c9b5fa018c37fec0a6d8c75 pada 41448da3e383f544fd391eec03ad1d0b745bd800. Semua berkas selain indeks dan empat probe atau skrip GCS dan S3 sama dengan arsip sebelum catatan integrasi ditambahkan. Indeks mempertahankan progres scope lain dan mencatat dua fitur 022 dalam kualifikasi lokal. Nomor 0005 masih unik dalam BTFS.

Di S3Probe, perintah copy, pemeriksaan ulang izin dan penghentian terkontrol dari 036 tetap tersedia bersama listOnly dan pilihan panel untuk read serta upload. Probe GCS mempertahankan rewrite. Pengujian lokasi mengaktifkan jalur BTFS dengan flag kompilasi khusus. Jalur produksi tetap nonaktif.

Validator Sol mengidentifikasi penyebab kegagalan kompilasi GCS saat integrasi. Proses kompilasi kedua dalam locations.py menghilangkan dependensi copy dari 036. Kini skrip memanggil build milik setiap provider sekali dengan sumber BTFS opsional sehingga flag SERVER_S3, penyimpanan privat dan implementasi salin tetap terpasang.

## Riwayat checkout asal

Basis 8e349c5 pada main, [keputusan dan rencana uji 0005](../../specs/btfs/0005-lokasi-dan-objek.md) di 106aaa2. Arsitek Astra menelusuri batas path lokal dan modul Swift. Leader Astra menulis spesifikasi, host dan uji. Validator Sol memeriksa kompilasi dan pemulihan profil.

## Jalur yang diuji

* TF02, TF03, TF04. LocationWorkspace merender dua panel AppKit, menyimpan model tab tanpa kredensial, dan memisahkan pergantian panel dari pengiriman. Klien memasok ID profil tetap. Sesi berubah saat tersambung ulang.
* TF05, TF15. Listing memeriksa byte key, versi, prefix, cursor dan kelengkapan sebelum menampilkan detail. Panel meminta nama baru ketika pemetaan tidak aman. Salin ke key baru tidak memanggil hapus. Worker memeriksa hak, dampak dan identitas lagi. Catatan unggahan aktif berada dalam memori worker kualifikasi. Restart menghilangkan hak bersih otomatis. Jangan mengadopsi sesi dari hasil daftar.
* TF06, TF10. QualificationStore menggunakan blob acak privat, bagian terpisah, SHA256 dan publikasi eksklusif dalam satu worker serial. Probe membandingkan hasil dua arah dengan cmp. Adaptor layanan memakai jurnal dan pemeriksaan native 015, 018 dan 020 secara terpisah. CloudSession terbatas pada loopback. Penamaan jenis provider dalam simulasi tidak mengesahkan endpoint tersebut.
* B03. Jalur C memeriksa akun, sesi, protokol, arah dan status nonproduksi sebelum meneruskan batch. VolumeRoute memeriksa pemilik, generasi dan arah. Fixture APFS dan WebDAV menguji pelepasan, penggantian, sambung ulang dan isi. Uji server memakai port dinamis dan prefix dependensi privat.

## Perbaikan

BUG-001. Kompilasi BTFS_VOLUME gagal karena benturan Right dengan Reservations.swift. Debugger Sol mengganti tipe milik BTFS menjadi LocationRight. Pemeriksaan tipe, uji citra APFS dan WebDAV lulus kembali. Validator juga menemukan identitas profil acak serta risiko pengulangan hapus dan abort setelah respons hilang. Profil kini memakai slot tetap dari pemilik. Pengujian menahan pengulangan mutasi ambigu.

Pemeriksaan awal python3 tools/check.py meluluskan 47 tes inti dan empat target. Lihat [pengujian akhir](test-report.md) untuk perintah, batas dan bukti pada revisi yang direview. Host ini dibangun oleh runner kualifikasi. Paket Blood produksi tidak mendaftarkan provider baru.

## REVIEW-007

Pada 3e1ce29 tombol Balik arah mengubah sumber dan tujuan tanpa memindahkan akun. Tukar panel mempertahankan akun sumber dan pilihan baris. Kedua tindakan memperbarui panah dan izin tanpa memulai pekerjaan. Uji bothDirections di LocationsProbe.swift menyalin dua muatan berbeda melalui tombol AppKit dalam satu workspace. Keempat salinan diperiksa kembali, termasuk dua sesudah tukar panel. Saat profil kehilangan hak tulis, arah ke profil tersebut nonaktif dan arah sebaliknya tetap tersedia.
