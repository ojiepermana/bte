# Review integrasi scope 038, 2027-01-02

**Reviewed by**: Codex (penulis: Astra dan Sol)
**Scope**: 15 berkas, 8e9c682 terhadap 8d9fac6
**Verdict**: Approve

## Summary

Integrasi menambahkan kontrak hak, adapter dan fixture lokal tanpa mengubah jalur keputusan sumber 023. Spesifikasi 0008 milik 023 tetap tersedia dan adapter memakai 0009. Tidak ditemukan blocker atau major dalam batas profil sintetis satu penulis; persetujuan ini hanya untuk pengembangan lokal, bukan kualifikasi layanan nyata atau aktivasi produksi.

## Strengths

- Niat dicatat sebelum mutasi dan hasil tanpa tanda terima tetap tidak pasti; rekonsiliasi tidak mengirim ulang.
- Pengujian mencakup korupsi staging, konflik, revisi berubah, daftar terpotong dan kehilangan respons. Hak produksi ditolak dan syarat eksternal dicatat per AC.
- Pembersihan adapter dibatasi pada hasil yang dicatat sebagai milik sendiri dan tidak terhubung ke penghapusan sumber 023.

## Test coverage

Review membaca diff 8d9fac6..8e9c682, spesifikasi 0008 dan 0009, kontrak dan matriks pengujian, serta riwayat review arsip. Laporan pengembangan menyatakan build empat target dan matriks tujuh jalur lulus; reviewer tidak menjalankan ulang tes tersebut. Fixture tidak membuktikan IAM, transport terlindung, layanan nyata atau konkurensi eksternal. Gate uji integrasi akhir tetap menjadi tanggung jawab sesi utama.

---

## Riwayat review checkout 038 sebelum integrasi

Bukti berikut berlaku untuk sumber arsip; rujukan rancangan adapter telah diselaraskan dari 0008 menjadi 0009.

# Review, scope 038, 2027-01-02

**Reviewed by**: Codex (penulis: Astra dan Sol)
**Scope**: 14 berkas, c28d087 terhadap 0dc2b69
**Verdict**: Changes requested

## Summary

Perubahan menambahkan kontrak hak Blood dan tujuh adapter referensi untuk lingkungan lokal sintetis. Jurnal menahan hasil yang tidak pasti dan produksi tetap dinonaktifkan. Namun, resume Azure dapat menerbitkan objek dengan prefiks yang tidak cocok sebelum mendeteksi kegagalan integritas; beberapa cabang penolakan penting juga belum dibuktikan oleh matriks.

## Major

### 🟠 Resume Azure tidak memeriksa isi blok sebelumnya, `providers/p1/cloud.py:230`
**Problem**: Pemeriksaan blok yang belum dikomit hanya membandingkan ID dan ukuran dengan token dan panjang prefiks. Blok dengan ID dan panjang yang sama tetapi byte berbeda diterima, kemudian `commit_block_list` menerbitkan objek sebelum `Transfer.reconcile` menemukan checksum salah.
**Why it matters**: Rancangan 0009 mensyaratkan prefiks dicocokkan ulang sebelum melanjutkan. Hasil yang korup sudah menjadi efek pada tujuan dan jurnal telah menerima tanda terima walaupun verifikasi gagal.
**Suggested fix**: Buktikan isi prefiks sebelum komit menggunakan mekanisme yang dapat diandalkan, atau tolak resume Azure jika hal tersebut tidak dapat dibuktikan. Tambahkan uji yang mengganti blok dengan byte berbeda berukuran sama sebelum resume dan memastikan tidak ada publikasi.

### 🟠 Cabang penolakan inventaris dan perubahan revisi belum diuji, `tests/macos/p1/matrix.py:24`
**Problem**: Peer hanya mengembalikan satu halaman lengkap dan revisi statis. Matriks tidak memicu token halaman lanjutan, hasil pencarian tidak lengkap, duplikasi nama, atau perubahan revisi objek di server selama pembacaan; pengujian `foreign` hanya memasok revisi yang sejak awal salah.
**Why it matters**: AC-3 dan keputusan 0009 mengandalkan penolakan daftar terpotong dan pemeriksaan revisi untuk menghindari hasil yang ambigu atau usang. Cabang kegagalan lintas layanan ini dapat dijalankan di fixture lokal dan belum mendapat bukti.
**Suggested fix**: Tambahkan skenario fixture untuk daftar terpotong dan ambigu per protokol yang relevan serta perubahan revisi di antara pemeriksaan dan pembacaan; pastikan operasi gagal tertutup tanpa publikasi keliru.

## Strengths

- Niat tersimpan sebelum mutasi, dan uji kehilangan respons memeriksa bahwa rekonsiliasi tidak mengirim ulang atau mengklaim objek pesaing.
- Kualifikasi layanan eksternal dicatat terpisah per AC dan fitur tetap terbuka tanpa aktivasi produksi.

## Test coverage

Matriks mencakup tujuh jalur, konflik nama, hak dasar, resume, pembacaan kembali, dan kehilangan respons; proses SIGKILL digunakan pada DAV dan SMB. Celah cabang negatif dan prefiks Azure dijelaskan di atas. Review ini membaca pengujian dan perubahan; tidak menjalankan ulang matriks.

# Review ulang, scope 038, 2027-01-02

**Reviewed by**: Codex (penulis: Astra dan Sol)
**Scope**: 14 berkas, 4a68392 terhadap 0dc2b69; perbaikan dibandingkan c28d087
**Verdict**: Changes requested

## Summary

Perbaikan Azure membandingkan isi prefiks dan hasil staging sebelum menyalin ke tujuan; matriks kini menguji kerusakan prefiks Azure dan penolakan daftar serta revisi pada fixture cloud. Namun jalur resume Drive, OneDrive dan Dropbox masih dapat memublikasikan prefiks staging yang berubah dengan panjang sama sebelum checksum mendeteksi kegagalan. Kondisi ini melanggar keputusan 0009 untuk mencocokkan prefiks sebelum melanjutkan.

## Major

### 🟠 Resume cloud lain belum membuktikan isi prefiks, `providers/p1/cloud.py:91`
**Problem**: Drive dan OneDrive hanya memeriksa offset sesi sebelum menyelesaikan unggahan; Dropbox pada baris 160 hanya mengirim offset. Tidak satu pun membandingkan byte prefiks yang sudah disimpan dengan `prefix` sumber. Jika fixture atau staging menyimpan byte berbeda dengan panjang sama, operasi `complete`/`finish` memublikasikannya, lalu `Transfer.reconcile` baru mendeteksi checksum salah setelah tujuan terbentuk dan tanda terima dicatat.
**Why it matters**: Perbandingan panjang bukan bukti isi. Profil lokal satu penulis mengurangi sumber perubahan, tetapi tidak membuktikan integritas prefiks, sementara rancangan 0009 dan AC-3 secara eksplisit meminta pencocokan prefiks. Objek yang salah sudah menjadi efek di tujuan.
**Suggested fix**: Buktikan byte staging sebelum publikasi dengan mekanisme yang andal atau tolak resume pada layanan yang tidak dapat membuktikannya. Uji masing-masing fixture dengan prefiks berbeda berukuran sama dan pastikan tujuan tidak terbit.

## Strengths

- Azure memakai namespace staging terpisah, memeriksa prefiks dan isi lengkap terhadap ETag, serta menguji korupsi dengan panjang sama.
- Fixture empat cloud kini memicu daftar terpotong, nama duplikat dan revisi berubah; hasil matriks lokal mencatat tujuh tes lulus.

## Test coverage

`.blood/038/matrix.log` mencatat 7 tes lulus, termasuk Azure, DAV, SMB dan empat fixture cloud. Review membaca log tersebut tanpa menjalankan ulang. Uji prefiks berubah untuk Drive, OneDrive dan Dropbox masih belum ada; hasil eksternal tidak disimpulkan dari fixture lokal.

# Review ketiga, scope 038, 2027-01-02

**Reviewed by**: Codex (penulis: Astra dan Sol)
**Scope**: 14 berkas, 2941532 terhadap 0dc2b69; perbaikan dibandingkan 4a68392
**Verdict**: Approve

## Summary

Perbaikan Drive, OneDrive dan Dropbox menyelesaikan sesi di ruang staging privat, membaca ulang byte lengkap dan menolak publikasi ke akar tujuan jika berbeda. Fixture kini merusak prefiks berukuran sama dan memeriksa inventaris tujuan tetap serta jurnal tidak pasti. Review menyetujui gate pengembangan lokal dengan batas profil 0009; ini bukan persetujuan kualifikasi eksternal atau aktivasi produksi.

## Strengths

- Publikasi staging hanya dilakukan setelah isi cocok, dan pengujian mencakup tiga jalur cloud yang sebelumnya bermasalah.
- Niat dan tanda terima tetap dipisahkan, sedangkan hak produksi ditolak dan persyaratan eksternal dicatat per AC.

## Test coverage

Matriks lokal mencakup tujuh adapter, penolakan daftar ambigu atau terpotong pada fixture cloud, revisi berubah, korupsi prefiks, konflik, respons hilang dan pemulihan jurnal. `.blood/038/matrix.log` mencatat tujuh tes lulus; review ini membaca log dan kode tanpa menjalankan ulang. Bukti fixture tidak membuktikan IAM, transport terlindung, perilaku layanan nyata atau konkurensi eksternal.
