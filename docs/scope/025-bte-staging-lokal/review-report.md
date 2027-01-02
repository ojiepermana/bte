# Review, main, 2027-01-02

**Reviewed by**: Sol high (penulis Astra 6.3)
**Scope**: 15 berkas, main pada 4312ea9 dibandingkan dengan 8e349c5
**Verdict**: Changes requested

## Ringkasan

Tinjauan statis mencakup diff, isi 15 berkas, kontrak 0013 AC1 sampai AC5 serta rekonsiliasi 0010 dan 0007. Indeks dan direktori kerja bersih saat pemeriksaan awal. Pemisahan bukti baca dan bukti per tujuan mendukung pemulihan unggah tanpa mengulang GET media. Reservasi awal memiliki celah saat proses mati atau penyimpanan jurnal gagal.

## Major

### 🟠 File tanpa klaim menghalangi pemulihan pemilik yang sama, `shared/macos/Staging.swift:220`

**Masalah** — `reserve` membuat `<owner>.stage` dengan `O_EXCL` sebelum mencatat identitasnya melalui `save` di baris 229. Jika proses mati di antaranya atau penulisan jurnal gagal sebelum rename, file kosong bertahan di luar jurnal. Saat restart, pencarian pada baris 213 tidak menemukan pemilik dan pembuatan eksklusif selalu gagal. Pembersihan pada baris 291 juga membutuhkan entri lengkap.

**Dampak** — Sesudah ruang kembali tersedia, pekerjaan yang sama tetap tertahan sebelum GET pertama. Kontrak pemulihan tahap baca pada 0013 butir 3 mengizinkan pengulangan aman. Pemulihan saat ini memerlukan intervensi di luar API host.

**Perbaikan yang disarankan** — Buat file dengan nama sementara acak di bawah kunci, simpan identitas serta niat reservasi yang dapat dipulihkan, lalu terbitkan nama final secara eksklusif. Saat restart rekonsiliasi kedua nama berdasarkan bukti milik pekerjaan. Lindungi file asing. Tambahkan uji penghentian tepat setelah pembuatan sebelum jurnal tersimpan dan kegagalan simpan awal. Ulangi dengan UUID yang sama lalu periksa satu GET media, satu publikasi dan kelangsungan file pengganti.

## Minor

### 🟡 Biaya jurnal meningkat seiring seluruh riwayat volume, `shared/macos/Staging.swift:308`

**Masalah** — Setiap salinan yang dibersihkan tetap menyimpan rencana, operasi dan seluruh bukti dalam `copies`. Setiap pemuatan memvalidasi semua entri dan setiap checkpoint menulis ulang seluruh riwayat pada baris 104–114. Kontrak host menetapkan satu direktori stabil per volume.

**Dampak** — Pada pekerjaan beruntun dengan satu slot, biaya kumulatif menulis jurnal tumbuh kuadratik terhadap jumlah file walau hanya satu salinan aktif. Ruang jurnal juga terus bertambah setelah pembersihan.

**Perbaikan yang disarankan** — Pisahkan riwayat terminal per pemilik dari daftar klaim aktif atau sediakan pemadatan dengan bukti bahwa host telah memindahkan hasil persisten. Pertahankan idempotensi pemanggilan ulang dan uji pengulangan setelah banyak pemilik selesai.

## Kekuatan

- `packages/bte/staging.blood:13` memisahkan alokasi terukur dari ruang puncak. Uji file renggang dan dua proses memeriksa klaim persisten serta kunci lintas proses.
- `providers/gcs/staging/GCSStage.swift:70` mengikat unggahan ke UUID operasi dan sidik seluruh isi. Uji dua tujuan menghitung publikasi saat balasan akhir hilang dan menolak bukti yang ditukar sebelum pembersihan.

## Cakupan pengujian

Uji Blood mencakup TF08, beberapa slot, hak berbeda, verifikasi, luapan dan ukuran tak diketahui. Probe loopback menguji posisi server, SIGKILL, perubahan generasi dan izin, volume, sidik isi, tautan, banyak tujuan dan replay pembersihan. Titik `reserved` pada `tests/macos/staging.py:138` terjadi sesudah jurnal tersimpan. Jendela kegagalan pada reservasi awal masih memerlukan uji regresi. Peninjau memeriksa kode dan hasil yang dicatat di [laporan pengembangan](development-report.md) secara statis. Kualifikasi eksternal tetap terbuka.

## Tinjauan ulang independen pada 5bfd31b

**Peninjau** Sol (penulis Astra 6.3 high)

**Cakupan** 16 berkas implementasi, pengujian dan dokumentasi serta riwayat tinjauan di atas, dibandingkan dengan 8e349c5.

**Putusan akhir** Disetujui. Kedua temuan pada 4312ea9 ditutup.

### Bukti perbaikan

- **Major** — `shared/macos/Staging.swift:259` membuat nama sementara acak dan menyimpan niat beserta identitas sebelum menerbitkan nama pemilik. Saat pemulihan, `finishReservation` pada baris 241 memeriksa identitas file kosong dan memasang nama secara eksklusif. `tests/macos/staging.py:153` menguji SIGKILL pada pembuatan, pencatatan niat dan pemasangan nama serta kegagalan tulis jurnal dengan batas ukuran file nol. Percobaan ulang memakai pemilik semula dan memeriksa satu GET media, satu versi serta keutuhan file asing.
- **Minor** — `shared/macos/Staging.swift:398` menyimpan bukti terminal per pemilik dan menyinkronkan direktori sebelum menghapus klaim aktif. Saat kedua catatan masih ada, baris 312–325 mensyaratkan kecocokan seluruh entri. `tests/macos/staging.py:200` menguji penghentian di antara kedua langkah, 12 pemilik, jurnal aktif yang kembali kosong, bukti rusak serta pemanggilan ulang pemilik pertama tanpa permintaan tambahan ke provider.

### Cakupan dan kekuatan

Peninjau memeriksa diff, implementasi, pengujian dan hasil yang tercatat di [laporan pengembangan](development-report.md) dan [BUG-001](bugs/BUG-001.md) secara statis. `git diff --check` lulus. Untuk 0013 AC1 dan AC2, inti Blood murni menghitung biaya berbagi dan sisa klaim dengan satu margin. Probe memeriksa batas tulis, alokasi renggang serta persaingan lintas proses. Untuk AC3 sampai AC5, koordinator memeriksa kembali hak, revisi dan sidik isi sebelum unggah. Jurnal per tujuan mempertahankan identitas operasi, posisi dan bukti terbit sesuai 0010 dan prinsip rekonsiliasi 0007. Uji loopback privat mencakup respons akhir hilang dan penolakan pembersihan ketika bukti tertukar. Kualifikasi layanan dan perangkat tetap terbuka.

## Tinjauan independen integrasi pada 901d9bb

**Peninjau** Sol high, penulis Astra 6.3.

**Cakupan** 21 berkas pada 901d9bb dibandingkan dengan 12e5d4d. Pemeriksaan statis juga mencakup perubahan arsip 8e349c5 sampai 4f2a84e melalui objek Git lokal.

**Putusan** Disetujui untuk integrasi lokal. Temuan baru berjumlah nol pada tingkat pemblokir, mayor, minor dan catatan ringan.

### Bukti integrasi

- Sembilan dari sepuluh berkas kode dan pengujian identik dengan arsip. Satu penyesuaian di `apps/probe/main.blood:16` mempertahankan cabang `executor` milik 052 bersama `stage`. Keduanya memilih perintah melalui argumen pertama. Kode adapter dan pengujian P2 milik 053 tetap sama dengan basis main.
- Spesifikasi [0013](../../specs/bte/0013-staging-lokal.md) mempertahankan seluruh isi setelah judul keputusan arsip. Nomor 0011 dan 0012 tetap tersedia bagi keputusan yang sudah masuk main. Penghitungan ulang 62 baris indeks menghasilkan P0 39/81, P1 0/24, P2 1/13 dan total 40/118. Kualifikasi eksternal tetap terbuka.
- Pada `providers/gcs/GCS.swift`, pemanggil staging memegang tanggung jawab menutup deskriptor pinjaman. Jalur unduh lama tetap mengelola file keluarannya sendiri. Di `providers/gcs/Resumable.swift`, pemulihan staging mencocokkan UUID operasi dan sidik isi sebelum melanjutkan unggahan. Kedua parameter opsional mempertahankan pemanggilan GCS yang sudah ada.

### Cakupan dan kekuatan

Empat uji inti memeriksa biaya, hak berbagi dan kapasitas. Probe lokal memeriksa pemulihan reservasi serta bukti akhir sesudah interupsi. Pengujian dua tujuan menghitung versi dan permintaan per tujuan saat balasan terakhir hilang. [Laporan pengembangan](development-report.md) mencatat 53/53 tes inti dan delapan kelompok staging pada sumber gabungan. Peninjau memeriksa perubahan dan bukti tersebut secara statis serta menjalankan `git diff --check` dengan hasil lulus.
