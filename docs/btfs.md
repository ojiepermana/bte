# Blood Transfer File Service (BTFS)

**PRD 1.0 · Draf untuk peninjauan · 28 Desember 2026**  
Aplikasi desktop mandiri · Antarmuka awal Bahasa Indonesia · Monorepo `blood-transfer`  
Kontrak bersama [Blood Transfer Engine](./PRD-BTE.md) · Aplikasi terpisah [Blood Download Site Manager](./PRD-BDSM.md)

## 1. Masalah yang diselesaikan

Saat memindahkan arsip dari server ke cloud, pengguna perlu mengetahui file mana yang dipindahkan, apakah isinya akan melewati laptop, berapa ruang yang dibutuhkan dan apa yang terjadi jika jaringan terputus. BTFS memperlihatkan sumber dan tujuan berdampingan, menghitung dampak sebelum eksekusi, lalu melaporkan hasil setiap file.

FileZilla Pro menjadi rujukan kebutuhan pengelolaan koneksi, penjelajahan, antrean dan perbandingan folder. Desain BTFS memberi kedua panel kebebasan memilih folder lokal, server atau cloud. Arah kerja ditentukan oleh pilihan pengguna. Panel kiri tidak selalu berarti lokal.

| Pengguna | Tugas utama | Ukuran keberhasilan usulan |
|---|---|---|
| Operator kantor dan pengelola NAS | Kirim ratusan file ke tujuan rutin | Seluruh file terpilih masuk hitungan atau memiliki alasan pengecualian. Tidak ada file hilang diam-diam |
| Administrator produksi | Mengendalikan akses tulis dan perubahan massal | Nol mutasi di profil baca saja dan nol perubahan produksi tanpa persetujuan yang sesuai |
| Pengelola object storage | Menyalin antar-bucket atau dari SFTP ke cloud | Setiap rute menampilkan metode, byte melalui komputer, ruang, izin, biaya tambahan yang mungkin dan syarat online |
| Pengelola arsip | Melanjutkan pekerjaan besar dan membuktikan isi | Nol campuran revisi, tujuan ganda atau penghapusan prematur pada 50 uji interupsi. Tujuan yang sukses tidak dikirim ulang |

**Contoh keputusan.** Pengguna memilih 12 arsip dari SFTP produksi berjumlah 100 GB untuk disalin ke GCS. Berkas terbesar 18 GB. Dengan satu staging aktif dan cadangan 2 GB yang disetujui, BTFS membutuhkan sedikitnya 20 GB ruang staging yang tersedia jika setiap staging boleh dibersihkan setelah hasilnya aman. Lalu lintas dasar sekitar 100 GB masuk dan 100 GB keluar. Bila verifikasi sumber harus membaca ulang seluruh file atau tujuan memerlukan baca balik, pratinjau menambahkan biaya masing-masing. Dengan hanya 15 GB bebas, jangan mulai pada asumsi file terbesar akan muat.

## 2. Batas dan keputusan rilis

BTFS memiliki panel, manajemen koneksi, daftar file, perintah pengguna, profil, pratinjau, perlindungan produksi, aturan dan keputusan sinkronisasi. BTE menyediakan kemampuan provider, operasi akses yang terjaga, transfer, antrean, verifikasi dan perlindungan sumber. Worker BTFS memiliki penyimpanan dan eksekusi. Desktop tidak menyalin aliran byte sendiri. Instalasi, akun, antrean dan pembaruan independen dari BDSM.

BTFS tidak mengambil tautan web, mengelola sesi browser atau menjadi layanan cloud yang menyimpan file pengguna. Pada P0, pekerjaan jarak jauh tetap dikendalikan worker lokal dan membutuhkan komputer aktif. CLI dan agent kelak merupakan bagian BTFS. Tidak ada daemon bersama yang menjadi syarat kedua aplikasi.

**P0** wajib untuk rilis pertama. **P1** tahap berikutnya. **P2** pengembangan lanjutan. Satu prioritas berlaku untuk setiap fitur berikut. Semua angka, metode tambahan dan prioritas yang belum ditetapkan pengguna merupakan usulan. Uji dalam PRD ini belum dijalankan.

### Kebutuhan rilis pertama

| ID | Prioritas | Kebutuhan dan ketergantungan | Hasil penerimaan minimum |
|---|---|---|---|
| BTFS-001 | P0 | Desktop Blood UI, worker mandiri Blood Lang dan SQLite 3. BTE-001, BTE-019 | Instalasi tunggal, pembaruan, dua peluncuran bersamaan dan penghapusan BDSM tidak mengubah antrean BTFS. TF01 |
| BTFS-002 | P0 | Dua panel universal, tab, riwayat navigasi, bookmark dan pasangan favorit | Buka dua koneksi remote dengan akun berbeda, tukar panel, pulihkan tab dan pastikan tidak ada transfer otomatis. TF02 |
| BTFS-003 | P0 | Connection Manager berversi, uji akses dan kesehatan per operasi. BTE-003, BTE-006 | Profil tanpa hak tulis tetap dapat dipakai membaca. Uji tidak membuat objek tanpa persetujuan. TF03 |
| BTFS-004 | P0 | Baca saja, perlindungan produksi, akses minimum, validasi host dan privasi. BTE-017, BTE-019 | Tindakan terlarang dari UI, drag and drop, profil atau antrean lama diblokir lagi oleh worker. TF03, TF04 |
| BTFS-005 | P0 | Penjelajahan, pencarian dan pengelolaan file. BTE-002, BTE-003, BTE-012, BTE-017 | Penelusuran berhalaman dan pembatalan pencarian tidak disalahartikan sebagai daftar lengkap. Mutasi tidak keluar akar. TF05 |
| BTFS-006 | P0 | Provider lokal, volume, FTP, FTPS, SFTP, S3, MinIO, R2 dan GCS. BTE-018, BTE-020 | Baca, tulis, daftar, putus sambung, verifikasi dan pembatasan nyata diuji per endpoint. TF06, TF10 |
| BTFS-007 | P0 | Transfer manual antarpanel, beberapa tujuan, Salin, Pindahkan dan retensi. BTE-004, BTE-005, BTE-016 | Ringkasan per file dan tujuan sesuai hasil. Mode yang tidak aman dinonaktifkan dengan alasan. TF07, TF11 |
| BTFS-008 | P0 | Simulasi arah, jumlah file, byte, metode, ruang, kebijakan nama dan biaya. BTE-006, BTE-012 | Pratinjau tidak memutasi data. Rencana usang harus ditinjau ulang. TF07, TF08 |
| BTFS-009 | P0 | Remote ke remote melalui staging lokal tervalidasi. BTE-010, BTE-014, BTE-018 | Gangguan unggah memakai staging yang masih sah setelah restart. Disk tidak cukup menahan pekerjaan. TF08, TF09 |
| BTFS-010 | P0 | Kendali antrean, prioritas, paralelisme, jadwal satu kali, batas bandwidth dan retry. BTE-007 hingga BTE-011, BTE-015 | Batas per akun, arah dan aplikasi dihormati. Jeda bertahan dan batal tidak menghapus objek final. TF09, TF12 |
| BTFS-011 | P0 | Integritas, resume, rekonsiliasi dan keputusan sumber. BTE-012 hingga BTE-017 | Respons akhir hilang tidak menggandakan objek. File yang dipakai BDSM tetap aman. TF10, TF11, TF13 |
| BTFS-012 | P0 | Profil transfer tersimpan dan peluncuran ulang manual. BTE-003, BTE-004 | Versi profil baru tidak mengubah pekerjaan lama. Perubahan tujuan membutuhkan pratinjau serta izin baru. TF14 |
| BTFS-013 | P0 | Pengelolaan dasar object storage | Navigasi prefix, metadata, detail versi dan operasi hanya muncul sesuai kemampuan. Rename semu tidak menghapus objek. TF10, TF15 |
| BTFS-014 | P0 | Perbandingan folder hanya baca | Hasil membedakan identik terbukti, kandidat sama, berbeda, hanya satu sisi, konflik dan tak diketahui. Nol mutasi. TF16 |
| BTFS-015 | P0 | Pemantauan, riwayat, notifikasi lokal dan pemulihan per item. BTE-008, BTE-009 | Jumlah hasil cocok dengan manifest. Notifikasi membuka item yang tepat tanpa rahasia. TF11, TF17 |
| BTFS-016 | P0 | Ketahanan, migrasi, aksesibilitas dan performa paket | TF01, TF17–TF19 serta seluruh ambang bagian 10 tercapai dalam lingkungan acuan |

### Tahap berikutnya dan pengembangan lanjutan

| ID | Prioritas | Fitur, alasan dan dependensi | Syarat aktivasi |
|---|---|---|---|
| BTFS-017 | P1 | Copy di sisi server. Mengurangi lalu lintas untuk pasangan yang kompatibel. BTE-021 | Verifikasi izin, prasyarat sumber serta tujuan dan hasil akhir. Tidak beralih diam-diam ke laptop |
| BTFS-018 | P1 | Streaming antar-remote melalui buffer terbatas. Mengurangi kebutuhan disk. BTE-022 | Tujuan lambat membatasi pembacaan dan titik resume terbukti pada kedua sisi |
| BTFS-019 | P1 | Update satu arah setelah perbandingan P0 | Operasi menambah atau memperbarui file terpilih, tanpa menghapus item yang hanya ada di tujuan. TF20 |
| BTFS-020 | P1 | Mirror satu arah dengan simulasi perubahan dan pagar penghapusan | TF21–TF23 wajib lulus sebelum penghapusan tersedia |
| BTFS-021 | P1 | Jadwal berulang, aturan, pemantau folder dan ringkasan hasil | Uji kejadian berulang, file masih ditulis, offline panjang dan pencegahan siklus. TF24 |
| BTFS-022 | P1 | WebDAV, SMB langsung, Google Drive, OneDrive, Dropbox, Backblaze B2 dan Azure Blob. BTE-023 | Kualifikasi terpisah untuk setiap layanan, izin dan arah |
| BTFS-023 | P1 | Operasi lanjutan object storage dan alat file massal | Simulasi sebelum perubahan metadata, pemulihan versi atau rename massal. Hasil parsial dapat diperiksa per objek |
| BTFS-024 | P1 | Linux dan Windows setelah acuan pertama | Buktikan distribusi, keystore, lifecycle, rendering dan koordinasi file pada masing-masing OS |
| BTFS-025 | P2 | Sinkronisasi dua arah | Baseline pasangan dan konflik edit atau hapus serentak dapat dipulihkan tanpa kehilangan isi. TF25 |
| BTFS-026 | P2 | CLI BTFS sebagai klien worker | Paritas izin, pratinjau, hasil terstruktur dan kegagalan aman tanpa dialog. TF26 |
| BTFS-027 | P2 | Remote agent BTFS sebagai konsumen BTE-024 | Laptop boleh mati hanya setelah pengakuan persisten, eksekutor tunggal dan akses mandiri. TF27 |
| BTFS-028 | P2 | SharePoint, MEGA, OpenStack Swift dan Box. BTE-024 | SDK, perizinan, lisensi dan kontrak pemulihan terbukti untuk tiap provider |

**Alasan prioritas.** GCS masuk P0 BTFS karena perpindahan data antara server dan cloud adalah alur utama. Di BDSM, GCS menjadi tujuan P1. Pada P0 BTFS, kebutuhan remote ke remote dipenuhi lewat staging. Optimasi copy server dan streaming memerlukan bukti kemampuan yang berbeda. Rekomendasi awal agent lebih dini digeser ke P2 karena agent memerlukan pengalihan kepemilikan dan kredensial tersendiri. Transfer manual serta profil yang dapat diperiksa tersedia lebih dahulu. Jadwal satu kali tidak memerlukan aturan berulang.

## 3. Ruang kerja dua panel

**Rancangan interaksi.** Satu jendela utama berisi bilah koneksi dan profil, dua panel yang dapat diatur lebarnya, bilah tindakan yang menyebut arah, dan laci antrean di bawah. Mode terang dan gelap, fokus terlihat, kontras teks normal minimal 4,5 banding 1, pembacaan status tanpa mengandalkan warna, pembesaran teks dan opsi kurangi gerakan tersedia. Semua operasi drag and drop mempunyai padanan keyboard.

| Area | Perilaku utama | Bila ada kendala |
|---|---|---|
| Panel aktif | Header memuat alias lokasi dan akun, jenis, penanda produksi atau baca saja, breadcrumb, tombol kembali, maju, naik dan muat ulang | Badge **Offline** atau **Daftar belum lengkap** tetap tampak. Cache lama tidak menjadi dasar tindakan destruktif |
| Tab | Setiap tab menyimpan lokasi, filter, pengurutan, posisi gulir dan pilihan. Lokasi kiri dan kanan dapat ditukar | Menutup tab tidak membatalkan antrean. Saat akun dicabut, tab menunggu akun yang sama |
| Bookmark | Menyimpan referensi koneksi dan path. Pasangan favorit membuka kedua lokasi dan arah pilihan | Koneksi hilang memerlukan pemetaan ulang. Membuka favorit tidak menyetujui mutasi |
| Daftar | Nama, jenis, ukuran, waktu, status, metadata kontekstual dan aksi. Pilihan jamak menampilkan jumlah dan total byte yang diketahui | Saat halaman tambahan belum termuat, bedakan pilih yang terlihat dari pilih seluruh hasil. Pilihan kedua memerlukan inventaris lengkap |
| Tindakan | **Salin ke kanan**, **Salin ke kiri**, **Pindahkan**, **Bandingkan**, **Simpan profil**. Sorot nama akun dan tujuan saat menyeret | Drag and drop default Salin dan membuka pratinjau. Menjatuhkan ke panel yang sama atau alias sumber diblokir bila hasil menunjuk file yang sama |
| Laci antrean | Ringkasan berjalan, menunggu, perlu tindakan, gagal, selesai dan riwayat. Detail grup → file → tujuan atau fase | Tutup laci tanpa menghentikan pekerjaan. Dari setiap kesalahan tersedia tindakan yang sesuai |

**Pencarian dan file.** Filter nama, pola, jenis, ukuran dan waktu dalam lokasi aktif. Pencarian rekursif selalu menyatakan akar, akun, cakupan dan apakah hasil lengkap. Batalkan tanpa menghapus pilihan yang telah sah. Folder tidak terbaca, perubahan selama pemindaian, paginasi terputus dan symlink yang tidak diikuti dinyatakan sebagai pengecualian, bukan nol file. Default tidak mengikuti symlink. Tampilkan atribut, salin path tersamarkan, buat folder, ubah nama, salin, pindahkan, hapus eksplisit dan periksa checksum hanya sesuai kemampuan. Jangan membuka atau mengeksekusi isi remote secara otomatis.

Sebelum penghapusan eksplisit, tampilkan lokasi, akun, jumlah file, total dan kemungkinan pemulihan. Periksa ulang revisi, izin, reservasi serta eksklusivitas. Jika provider tidak memungkinkan tindakan aman, nonaktifkan. Jangan menghapus akar profil atau menganggap penghapusan di cloud selalu dapat dipulihkan. Batalkan pilihan yang sudah berubah. Penghapusan manual, pembersihan sumber akibat transfer dan penghapusan Mirror adalah tiga tindakan berbeda.

## 4. Connection Manager dan kemampuan lokasi

Simpan alias unik, lingkungan, jenis lokasi, akun, referensi rahasia OS, host atau endpoint, port, akar yang diperbolehkan, mode koneksi, kebijakan koneksi aman, batas paralel, bandwidth dan konflik nama. Beri setiap perubahan versi tersendiri. Akun atau endpoint berbeda pada nama profil yang sama tidak mewarisi persetujuan.

1. Pengguna memilih **Koneksi baru**, jenis lokasi dan hak yang diperlukan. Periksa format, akses minimum dan identitas layanan. Minta rahasia melalui mekanisme OS atau autentikasi resmi.
2. **Uji koneksi** melaporkan keterjangkauan, autentikasi, daftar dan baca secara terpisah. Uji tulis, resume, baca balik dan pembersihan memakai item sementara unik hanya setelah persetujuan. Profil baca saja tidak boleh melakukan uji tulis. Bila sisa tes tidak dapat dibersihkan, sebutkan item dan tindakan lanjutan.
3. Tampilkan kemampuan, waktu uji, akun dan batas yang terdeteksi. Kedaluwarsa akses, perubahan host key, revisi konfigurasi atau kegagalan izin memerlukan pemeriksaan baru. Tes berhasil tidak menjamin operasi berikut akan diterima.
4. Saat membuka kembali profil, tampilkan lokasi terakhir yang masih diizinkan. Akun terputus menahan seluruh pekerjaan terkait yang memerlukan akses itu. Sambungkan ulang atau batalkan tanpa memilih akun alternatif diam-diam.

| Lokasi P0 | Data tambahan dan kemampuan yang ditargetkan | Pembatasan yang wajib tampak |
|---|---|---|
| Lokal dan disk eksternal | Akar, identitas volume, ruang, izin, aturan kapitalisasi dan nama | Volume salah atau identitas berubah menahan operasi. Tidak menulis ke mount point kosong |
| Network drive terpasang | Identitas volume dan share, akses baca, tulis, rename dan penguncian | Dukungan melalui filesystem OS. SMB langsung P1 dan diuji terpisah |
| FTP | Mode pasif, mode biner, daftar, restart baca dan tulis diuji terpisah | Tampilkan peringatan dan persetujuan eksplisit untuk koneksi tanpa enkripsi. Larang untuk profil produksi |
| FTPS | TLS pada kontrol dan data, validasi rantai serta nama host | Sertifikat tidak sah menghentikan operasi. Tidak ada peralihan diam-diam ke FTP |
| SFTP | Host key, akun, kunci atau metode autentikasi yang disetujui | Verifikasi sidik jari pada koneksi awal. Perubahan memblokir pekerjaan. Prefiks yang cocok saja tidak membuktikan revisi |
| Amazon S3 | Region, bucket, prefix, izin, checksum, versi, multipart dan kondisi tulis | Tidak menyamakan ETag multipart dengan checksum penuh dan tidak menganggap versioning selalu aktif |
| S3-compatible | Endpoint HTTPS khusus, gaya alamat, region, bucket dan prefix | MinIO dan Cloudflare R2 menjadi dua target kualifikasi terpisah. Jangan menyimpulkan kompatibilitas dari label S3 |
| Google Cloud Storage | Akun resmi, proyek bila diperlukan, bucket, prefix, generasi, CRC32C dan sesi resumable | Generasi basi menghentikan mutasi. Periksa offset pada server dan lindungi URI sesi. Gunakan kontrak BTE-020 |

**Baca saja** menolak unggah, rename, hapus, buat folder, perubahan metadata, penimpaan, uji tulis dan pemindahan yang akan menghapus sumber itu. Membaca dari lokasi tersebut untuk Salin dapat diizinkan. Jika izin server lebih sempit, selalu gunakan irisan izin.

**Produksi** ditandai dengan teks dan ikon permanen. Usulan awal memakai mode baca saja sampai hak diubah secara eksplisit. Untuk mutasi, minta pratinjau baru dan konfirmasi alias lokasi serta jumlah item. Penimpaan dan penghapusan membutuhkan persetujuan khusus yang tidak disimpan oleh profil. Pekerjaan terjadwal yang belum memiliki izin sesuai berhenti di **Perlu persetujuan**. Tidak ada penghapusan produksi tanpa kehadiran pengguna. Perubahan lingkungan membatalkan konfirmasi lama.

## 5. Alur transfer dan pratinjau

1. Aktifkan panel sumber. Pilih file, folder atau kombinasi keduanya. Tekan tindakan berarah, gunakan keyboard atau seret ke tujuan. Tambahkan tujuan lain bila diperlukan. BTFS menolak duplikasi pilihan induk dan anak yang sama serta menggabungkan tujuan identik.
2. Buat inventaris per file dan revisi. Bedakan folder kosong yang dapat direpresentasikan dari prefix virtual. Tampilkan yang gagal dibaca. Jika sebagian tidak terbaca, izinkan hanya Salin atas subset yang secara eksplisit ditinjau ulang. Jangan menawarkan Pindahkan atau Mirror untuk inventaris tidak lengkap.
3. Bandingkan kemampuan, identitas dan konflik dengan BTE. Tampilkan kartu persetujuan berikut. Pengguna dapat mengubah pilihan dan menghitung ulang tanpa mengubah file.
4. Setelah konfirmasi, bekukan snapshot per file dan buat satu pekerjaan per tujuan wajib. Lakukan validasi ulang saat eksekusi, termasuk profil, akun, kapasitas, revisi, reservasi dan jadwal. Jika ada perubahan material, minta persetujuan baru.
5. Worker memproses setiap file sesuai metode. Riwayat menunjukkan hasil per tujuan, keputusan sumber dan item yang masih memerlukan tindakan. Jangan mengulang seluruh kelompok karena satu item gagal.

### Informasi wajib sebelum mulai

| Pertanyaan | Jawaban yang ditampilkan |
|---|---|
| Apa yang diproses? | Sumber, akun, tujuan, arah, mode, versi profil, jumlah file, folder, byte logis, item tak terbaca atau dikecualikan dan bukti kelengkapan |
| Apa yang akan berubah? | Daftar baru, diperbarui, konflik, dilewati, penimpaan, penghapusan yang mungkin, nama hasil dan konsekuensi bagi sumber |
| Di mana byte mengalir? | Metode tiap pasangan lokasi, eksekutor, estimasi masuk serta keluar melalui komputer, baca balik, ketergantungan jaringan dan kebutuhan laptop tetap aktif |
| Berapa ruang dan biaya? | Ruang akhir pada tujuan, puncak staging beserta margin, ruang bebas, kemungkinan egress dan permintaan API. Tampilkan **Belum diketahui** bila tarif atau ukuran tidak tersedia |
| Apa yang dapat dipulihkan? | Kemampuan resume per tahap, bukti verifikasi, jumlah tujuan wajib, tindakan yang memerlukan izin, jadwal dan batas laju |
| Mengapa tombol tidak aktif? | Jelaskan penyebab seperti tujuan sama, akses terbatas, ruang kurang, identitas berubah atau metode tidak didukung. Tawarkan pilihan aman yang relevan |

**Konflik.** Default **Simpan dengan nama baru**, alternatif tanya, lewati, bandingkan isi, atau timpa secara eksplisit dengan prasyarat kuat. Tampilkan benturan antar-file dalam kelompok, perbedaan huruf besar dan kecil, Unicode, nama terlarang dan perubahan slot nama. Pertahankan nama yang sudah dipilih selama retry. Jika jaminan penulisan tidak memadai atau nama berubah saat publikasi, tahan item. Tidak ada timpa diam-diam.

### Jalur data dan kapasitas

| Arah | Metode P0 | Perkiraan untuk S byte dan kondisi penolakan |
|---|---|---|
| Lokal → lokal | Salin ke hasil sementara di lokasi tujuan lalu verifikasi dan publikasikan | Ruang tujuan sampai S selain file lama. Jangan asumsikan rename lintas volume atau penghematan ruang. Tolak sumber dan tujuan identik |
| Lokal → remote | Unggah langsung dari revisi lokal terlindungi | S keluar per tujuan. Tambahkan S masuk untuk baca balik penuh per tujuan bila perlu. Tanpa hak tulis, tahan |
| Remote → lokal | Unduh ke file kerja lokal lalu publikasikan setelah verifikasi | S masuk dan ruang lokal S. Periksa ruang termasuk file yang sudah ada. Volume berubah menghentikan tindakan |
| Remote → remote | Staging lokal penuh per file, lalu unggah ke satu atau beberapa tujuan | Sekitar S masuk sekali dan S keluar per tujuan. Tambahkan pembacaan pembuktian revisi atau verifikasi bila diperlukan. Tanpa ruang, izin staging atau bukti stabil, tahan |

Lokasi jaringan yang terpasang dihitung sebagai volume dari sisi akses. Tampilkan juga estimasi lalu lintasnya apabila diketahui. Jangan menjanjikan transfer tanpa jaringan hanya karena kedua lokasi terlihat sebagai folder lokal.

Ruang staging puncak adalah jumlah ukuran file yang boleh menghuni staging bersamaan, ditambah sisa staging yang belum boleh dihapus dan margin yang ditampilkan. Bandingkan terhadap ruang volume yang dapat digunakan tanpa menghitung dua kali alokasi yang sudah ada. Jika ukuran tidak diketahui, blokir staging sampai ukuran dikonfirmasi atau ada batas maksimum yang disetujui dan dicadangkan. Uji ulang sebelum tiap berkas. Bila hasil sementara sebelumnya masih diperlukan, tahan penerimaan berkas berikutnya sampai ada kapasitas.

```mermaid
flowchart TD
  A["Sumber remote"] --> B{"Inventaris dan ruang cukup?"}
  B -->|Tidak| C["Tahan dan jelaskan"]
  B -->|Ya| D["Simpan staging privat"]
  D --> E{"Revisi dan isi sah?"}
  E -->|Tidak| C
  E -->|Ya| F["Kirim per tujuan"]
  F --> G{"Hasil akhir"}
  G -->|Gangguan aman| H["Lanjut dari staging sah"]
  H --> F
  G -->|Tidak pasti| I["Rekonsiliasi di tujuan"]
  I -->|Belum terbukti| C
  I -->|Cocok| J["Catat bukti"]
  G -->|Terverifikasi| J
  J --> K["Tinjau sumber dan bersihkan staging yang bebas"]
```

BTE memisahkan checkpoint tahap baca dan tulis. Jika hasil tahap pertama sudah utuh, gunakan kembali hanya setelah memeriksa bukti, identitas dan izin. Jangan mengulangi baca sumber karena satu unggah terputus. Jika perubahan sumber membatalkan rencana atau staging rusak, tahan dan tawarkan rencana baru. Jangan menghapus staging terakhir yang diperlukan untuk pemulihan.

**P1.** Copy server hanya jika provider dapat menjalankan kombinasi sumber dan tujuan secara sah, termasuk syarat revisi dan publikasi. Misalnya copy dalam S3 atau rewrite dalam GCS. Streaming antar-remote tetap melewatkan byte melalui komputer, membatasi buffer dan memperlambat pembacaan saat tujuan lambat. Resume memerlukan titik bersama yang terbukti. Tawarkan metode lain dengan estimasi baru jika prasyarat gagal. **P2.** Eksekusi melalui agent mengubah lokasi eksekutor dan biaya, sesuai bagian 9.

## 6. Hasil transfer, antrean dan object storage

**Salin** adalah default. **Pindahkan** dan **Salin dengan retensi** hanya tersedia untuk sumber yang dapat dikoordinasikan secara eksklusif dan diperiksa revisinya. P0 memprioritaskan sumber lokal terlindungi. Sumber remote yang dapat digunakan klien lain tanpa koordinasi hanya menawarkan Salin. Untuk retensi tersedia 1 jam, 24 jam, 7 hari atau durasi khusus sejak tujuan wajib terakhir terverifikasi. Sediakan **Batalkan penghapusan**.

Semua tujuan yang dikonfirmasi wajib untuk setiap file. Hanya setelah bukti akhir lengkap, revisi sumber sama, hasil masih sah, tenggat terpenuhi dan tidak ada pekerjaan atau komitmen simpan lain, BTE boleh menghapus sumber. Inilah batas per file, bukan transaksi atomik satu folder. Jangan menghapus direktori sumber secara rekursif berdasarkan sukses sebagian. Jika penghapusan gagal, tawarkan **Ulangi penghapusan** tanpa mengirim ulang.

| Tampilan | Tindakan yang tepat |
|---|---|
| Antre, menunggu jadwal, aktif, dijeda | Ubah urutan atau prioritas, batasi laju, jeda, lanjut atau batalkan item terpilih. Tampilkan tahap, laju masuk dan keluar, byte unik, total dan ETA bila tersedia |
| Menunggu akses, volume atau ruang | Hubungkan akun yang sama, pasang volume yang benar, pilih ulang staging dengan persetujuan atau bebaskan ruang |
| Hasil belum pasti | **Periksa hasil** menjalankan rekonsiliasi. Tahan retry, perubahan nama dan penghapusan hingga ada bukti |
| Terkirim tetapi belum terverifikasi | Jelaskan metode bukti yang kurang dan biaya baca balik. Ukuran saja tidak cukup. Sumber dipertahankan |
| Gagal sebagian | Tampilkan hasil dan alasan tiap tujuan. **Ulangi yang gagal** hanya memilih pekerjaan yang aman diulang |
| Sedang digunakan oleh pekerjaan lain | Tahan hapus, rename, pindah dan timpa. Tawarkan tunggu, tujuan lain atau Salin bila revisi stabil. Tidak ada tombol paksa untuk melepaskan reservasi BDSM |
| Selesai atau dibatalkan | Tampilkan lokasi akhir, bukti, keputusan sumber dan sisa sementara. Batal saat hasil tak pasti menahan hapus sumber meskipun hasil ditemukan kemudian |

**Kendali.** Usulan awal dua pekerjaan aktif global, maksimum dua per koneksi dan satu file staging aktif. Batas terkecil berlaku. Terapkan laju masuk dan keluar terpisah per aplikasi, profil dan pekerjaan. Jendela satu kali memakai zona waktu pilihan dan UTC. Jika satu-satunya jendela habis selama offline, minta waktu baru. Jangan mengeksekusi otomatis di luar izin. Lima retry otomatis maksimum hanya untuk gangguan sementara yang aman. Jadwal, jeda manual dan login tidak menghabiskan kuota. Jeda manual bertahan setelah restart.

**Object storage P0.** Tampilkan bucket yang berhak diakses atau buka langsung bucket yang diizinkan. Jelajahi prefix dan objek berhalaman, lihat ukuran, tipe konten, waktu, metadata, checksum, kelas penyimpanan dan versi bila tersedia. Objek nol byte tidak selalu folder. Satu key dapat berbenturan dengan struktur lokal. Tampilkan pemetaan dan minta keputusan. Tangani sesi multipart milik BTFS sendiri dan tampilkan sisa yang perlu dibersihkan. Jangan menghapus sesi milik klien lain.

Rename yang tidak didukung secara langsung tidak boleh tampil sebagai operasi atomik. Tawarkan Salin ke key baru, tanpa menghapus objek lama otomatis. Perlihatkan bila penghapusan akan membuat penanda penghapusan, mempertahankan versi lama atau diblokir retensi provider. Jika dampaknya tidak diketahui, tahan tindakan. **P1** mencakup perubahan metadata massal, pemulihan versi, pembuatan daftar checksum dan penggantian nama massal dengan simulasi, perlindungan versi dan hasil per item.

## 7. Profil, perbandingan dan sinkronisasi

**Transfer manual** berlaku untuk pilihan saat ini. **Profil transfer** menyimpan pasangan lokasi atau beberapa tujuan, arah, akar, filter, pengecualian, mode, kebijakan konflik, verifikasi, batas dan preferensi jadwal. Bookmark hanya membuka lokasi. Menyimpan profil tidak menjalankan transfer. Setiap peluncuran profil membangun inventaris dan pratinjau baru. Ekspor profil menghilangkan rahasia, URI sesi dan persetujuan tindakan berisiko.

| Operasi | Perubahan yang diusulkan | Saat bukti kurang |
|---|---|---|
| Bandingkan P0 | Tidak membuat perubahan. Cocokkan path relatif, tipe, ukuran, waktu dengan toleransi dan checksum jika diizinkan | Tampilkan kandidat sama, berbeda, hanya kiri atau kanan, konflik, tak diketahui atau identik terbukti. Ukuran dan waktu saja bukan bukti isi |
| Update P1 | Satu arah. Tambah item baru dan perbarui item berbeda yang dipilih. Pertahankan item yang hanya ada di tujuan | Jam berbeda, perubahan kedua sisi atau bukti tidak cukup memerlukan keputusan. Tidak ada hapus |
| Mirror P1 | Satu arah. Setelah Salin dan verifikasi, hapus hanya kandidat yang telah lolos pengaman di bawah | Sumber tak pasti, rencana berubah atau konfirmasi kedaluwarsa menghentikan penghapusan |
| Dua arah P2 | Bandingkan kedua sisi dengan baseline pasangan terakhir yang berhasil. Bedakan file baru, berubah dan dihapus | Saat kedua sisi berubah, simpan keduanya atau minta keputusan. Tanpa baseline tepercaya, bangun ulang dalam mode perbandingan |

**Mirror dengan pengaman.** Penghapusan di sini menyelaraskan tujuan dengan sumber. Hak untuk menghapus tujuan tidak pernah berasal dari mode Pindahkan. Pengguna harus dapat membaca dampak sebelum satu file pun diubah.

1. Pindai sumber dan tujuan sampai seluruh halaman selesai. Pastikan akun, akar, revisi, cakupan filter dan identitas volume sesuai. Kecualikan secara simetris file yang dilindungi atau difilter. Tolak akar yang bertumpang tindih, symlink ke luar akar dan cakupan yang berubah.
2. Bedakan **kosong terkonfirmasi**, **tidak tersedia** dan **hasil parsial**. Koneksi putus, timeout, izin hilang, mount lepas dan halaman tidak lengkap membatalkan simulasi. Hentikan semua penghapusan. Jika sumber sah kosong sementara tujuan berisi file, usulan P1 memblokir pengosongan melalui Mirror. Tawarkan pemeriksaan manual terpisah.
3. Simulasikan tanpa menulis. Kelompokkan tambah, perbarui, lewati, konflik, tak diketahui dan hapus beserta jumlah file, byte, daftar path dan pemulihan yang tersedia. Ikat persetujuan ke ID simulasi, dua snapshot, filter, akun, jumlah dan daftar persis kandidat hapus.
4. Usulan batas P1 adalah **maksimum 100 file dan maksimum 5% dari jumlah file tujuan dalam cakupan**, dibulatkan ke bawah. Keduanya harus dipenuhi. Misalnya 1.000 file mengizinkan paling banyak 50 kandidat sebelum konfirmasi. Jika terlampaui, blokir seluruh tahap hapus tanpa membaginya otomatis menjadi batch kecil. Bila penyebut nol, tidak ada kandidat yang boleh dihapus.
5. Minta konfirmasi eksplisit setiap simulasi yang mengandung penghapusan, meski masih di bawah batas. Tampilkan alias tujuan dan jumlah file yang harus dikonfirmasi. Jangan menyimpan persetujuan permanen di profil atau jadwal. Produksi juga tunduk pada perlindungan bagian 4.
6. Dahulukan penyalinan dan verifikasi seluruh perubahan wajib. Jika satu gagal atau belum pasti, jangan mulai tahap hapus. Periksa ulang sumber dan daftar kandidat setelah memperhitungkan perubahan milik pekerjaan sendiri. Perubahan lain membatalkan persetujuan dan memerlukan simulasi baru.
7. Sebelum tiap hapus, pastikan sumber masih tersedia dan snapshot tetap sah, item memang tidak ada di sumber, revisi tujuan sama serta hak eksklusif dan prasyarat mutasi tersedia. Jika tidak terjamin, hanya tawarkan Update. Bila koneksi putus, hentikan permintaan hapus baru, rekonsiliasi permintaan yang sudah dikirim dan laporkan hasil parsial. Jangan menjanjikan rollback lintas provider.

## 8. Otomasi, pemantauan dan notifikasi

| Fitur | Perilaku dan batas |
|---|---|
| Monitor P0 | Tampilkan jumlah antre, aktif, menunggu dan gagal per koneksi, laju, sisa byte, ruang staging dan sebab penundaan. Jangan memeriksa semua server terus-menerus ketika diam |
| Riwayat P0 | Kelompok, ID rencana dan file, akun tersamarkan, alias, waktu, metode, ukuran, byte ulang, status tujuan, verifikasi dan keputusan sumber. Filter, periksa detail atau buka lokasi yang diizinkan |
| Notifikasi P0 | Notifikasi lokal sesuai izin untuk selesai, gagal sebagian, ruang rendah atau perlu autentikasi. Gabungkan per kelompok. Sembunyikan nama sensitif dan buka item yang benar saat dipilih |
| Jadwal berulang P1 | Zona pilihan, waktu UTC, jendela, kondisi jaringan dan baterai. Setelah offline panjang gunakan jendela sah berikut dan jangan menumpuk eksekusi profil yang sama |
| Pemantau folder P1 | Awali dengan folder lokal. Tunggu file stabil dan penulisan selesai, abaikan staging dan file sementara milik produk. Rekonsiliasi saat event hilang atau worker restart |
| Aturan P1 | Pilih profil berversi berdasarkan lokasi, pola, ekstensi, ukuran, waktu dan tag. Deduplicasi per revisi file serta pemicu. Cegah siklus hasil kembali menjadi sumber. Hanya tujuan yang diberi izin eksplisit |
| Ringkasan otomasi P1 | Ringkas item sukses, tertunda dan butuh keputusan. Tindakan tanpa persetujuan yang sah berhenti. Jadwal Mirror boleh menghasilkan simulasi saja sampai dikonfirmasi |

## 9. CLI, agent dan ketersediaan

**CLI BTFS P2** menawarkan operasi copy, move, sync, mirror, verify, profile dan agent lewat kebijakan BTFS yang sama. CLI lokal menyerahkan permintaan ke worker pengguna yang sama dengan ID idempoten. Sediakan simulasi, hasil yang dapat dibaca manusia dan keluaran terstruktur dengan ID pekerjaan, status akhir, kegagalan parsial dan kode keluar yang dapat dibedakan. Mode noninteraktif menolak kebutuhan persetujuan yang belum terpenuhi. Jangan melewatkan rahasia dalam argumen proses.

**Remote agent BTFS P2** hanya masuk akal untuk lokasi yang dapat dijangkau agent secara mandiri. Pendaftaran membutuhkan identitas agent yang disetujui, kanal terautentikasi, izin terbatas per lokasi, kredensial milik agent, pencabutan akses dan riwayat tindakan. Jangan menyalin Keychain laptop atau menunjuk path lokal laptop yang tidak tersedia di agent.

| Status | Pemilik eksekusi | Dampak menutup laptop |
|---|---|---|
| Lokal atau masih menunggu pengiriman permintaan | Worker lokal. Pekerjaan lokal tidak berubah menjadi pekerjaan agent otomatis | Transfer lokal berhenti. Lanjut setelah perangkat aktif dan rekonsiliasi |
| Permintaan dikirim, balasan belum diterima | Status kepemilikan belum pasti. Bekukan eksekusi lokal dan cari ID yang sama di agent | Tidak dapat menjamin kelanjutan. Jangan menjalankan dua salinan |
| Diterima persisten dengan ID agent dan ID pekerjaan, sumber serta tujuan mandiri | Agent satu-satunya eksekutor. Laptop memantau dan mengambil riwayat saat tersambung | Laptop boleh dimatikan. Agent, jaringan dan storage harus tetap tersedia |
| Agent tidak dapat dihubungi setelah menerima | Agent tetap pemilik sampai rekonsiliasi | Tampilkan waktu kontak terakhir. Perintah batal berstatus menunggu konfirmasi. Jangan mengalihkan otomatis ke lokal |

## 10. Data, keamanan dan target nonfungsional

Satu worker Blood Lang per pengguna OS untuk BTFS, SQLite 3 pada disk lokal dalam `btfs.sqlite`, UI Blood UI dan BTE yang dibundel. Tidak ada koneksi ke `bdsm.sqlite`. IPC lokal memeriksa identitas pengguna, versi dan bentuk pesan. Jika worker ada, peluncuran berikut menggunakannya. Tutup jendela mempertahankan pekerjaan bila mode latar aktif, atau menawarkan keluar tertib bila dinonaktifkan. **Keluar sepenuhnya** menghentikan penerimaan, menyimpan checkpoint dan berhenti. Saat login, mulai hanya jika diizinkan. Setelah restart, rekonsiliasi sebelum melanjutkan. Jeda manual tidak hilang.

| Kelompok penyimpanan | Data dan perlindungan |
|---|---|
| Koneksi dan navigasi | Versi, alias, lingkungan, batas akses, kemampuan bertanggal, tab, favorit dan bookmark. Cache sumber ditandai waktu serta kelengkapan |
| Profil, simulasi dan persetujuan | Snapshot lokasi, revisi, cakupan, keputusan pengguna dan kedaluwarsa. Perubahan tidak berlaku surut pada antrean |
| Eksekusi | Grup, rencana, tujuan, checkpoint, bagian, sesi terlindungi, niat, bukti, tenggat dan pemilik eksekusi. BTE-010 dan BTE-019 |
| Staging | Direktori privat per pengguna, referensi pekerjaan, identitas file, ukuran, hash, pemegang aktif dan status pembersihan. Tidak ada isi file besar di SQLite |
| Riwayat | Peristiwa tersamarkan dan keputusan per file. Pembersihan riwayat tidak menghapus objek atau bukti aktif. Usulan retensi riwayat selesai 90 hari, dapat diubah |

Gunakan WAL, foreign keys aktif, transaksi singkat dan `synchronous=FULL`, dengan cadangan konsisten sebelum migrasi. Jika migrasi gagal, jangan melakukan mutasi. Saat pemulihan cadangan, periksa ulang reservasi, staging dan efek eksternal. Hapus hanya staging milik BTFS yang tidak lagi diperlukan. Jika pembersihan gagal, tampilkan ruang yang tertahan dan tindakan aman. Uninstall mempertahankan file pengguna dan tidak menghapus data aplikasi lain.

Simpan rahasia di layanan OS dengan namespace sendiri. Jika penyimpanan aman tidak tersedia, gunakan sesi sementara atau minta autentikasi ulang. Jangan mencatat kata sandi, kunci privat, URI sesi, token, URL bertanda tangan atau path sensitif dalam diagnostik. Telemetri eksternal nonaktif secara default. Ekspor hanya setelah pratinjau. Terapkan batas transport dan validasi FFI dari [PRD BTE](./PRD-BTE.md). Jangan gunakan TLS atau kriptografi bawaan Blood untuk produksi.

**Target usulan.** Mac Apple Silicon, acuan macOS 15+, RAM 16 GB dan SSD lokal. Ukur build rilis beserta worker dan dependensi native. Catat OS, compiler, versi BTE, latensi server, jumlah file, byte masuk serta keluar, waktu verifikasi, puncak disk dan RSS. Angka ini belum merupakan hasil benchmark.

| Kondisi | Ambang penerimaan |
|---|---|
| Worker tanpa UI atau tugas selama 10 menit | CPU rata-rata < 0,5% satu core dan RSS maksimum 40 MiB |
| Dua panel dan riwayat 100.000 entri lokal | Tampilan lokal awal maksimal 2 detik. Pemilihan, filter dan tindakan lokal p95 maksimal 150 ms pada 100 percobaan. Waktu server dilaporkan terpisah |
| Dua transfer aktif total 100 Mbit/s selama 15 menit | Usulan RSS total maksimal 250 MiB, CPU rata-rata < 20% satu core. Biaya verifikasi dicatat terpisah |
| File 100 GB dan target lambat | Buffer isi maksimal 16 MiB per pekerjaan aktif. Tidak ada alokasi sebesar file. Staging tidak melewati kuota yang disetujui |
| Pembaruan UI | Progres maksimal 5 kali per detik, laju 2 kali per detik, ETA sekali per detik. Status penting langsung. Render hanya baris terlihat |
| 50 interupsi terkontrol | Nol korupsi, duplikasi terverifikasi dan penghapusan tanpa bukti. Setiap hasil tak pasti memberi langkah pemulihan |

## 11. Matriks penerimaan dan syarat rilis

Gunakan data sintetis, akun berbeda untuk baca dan tulis, checksum independen serta penghitungan objek dan versi sebelum dan sesudah gangguan. TF01–TF19 wajib untuk P0. Kasus berikutnya menguji fitur sesuai prioritasnya dan tidak menjadi syarat aktivasi P0.

| ID | Skenario | Hasil yang diterima |
|---|---|---|
| TF01 | Pasang hanya BTFS, buka dua kali, perbarui lalu lepas BDSM bila terpasang | Satu worker BTFS. Akun, antrean dan database BTFS tetap berfungsi |
| TF02 | Dua remote, dua akun, beberapa tab dan pasangan favorit | Arah sesuai pilihan, keadaan pulih dan tidak ada transfer otomatis |
| TF03 | Uji profil baca saja dan profil yang boleh diuji tulis | Tidak ada uji tulis tanpa izin. Laporkan sisa tes dan kemampuan masing-masing |
| TF04 | Seret file ke produksi, ubah izin setelah pratinjau dan ganti host key | Worker menahan mutasi. Konfirmasi lama tidak berlaku. Tidak ada penurunan keamanan |
| TF05 | Paginasi putus, symlink keluar akar, folder tak terbaca dan dua nama bentrok | Inventaris ditandai parsial, tindakan berisiko diblokir dan konflik ditampilkan |
| TF06 | Untuk setiap provider P0, uji lokal ke lokasi dan sebaliknya termasuk file > 4 GB | Isi akhir cocok. Kemampuan resume dan batas profil tercatat. Volume lepas tidak digantikan folder lokal |
| TF07 | Salin beberapa file ke dua tujuan, lalu ganti versi satu file sebelum mulai | Jumlah dan byte sesuai inventaris unik. File berubah ditahan. Tidak ada penghapusan sumber |
| TF08 | Simulasikan SFTP ke GCS 100 GB, file terbesar 18 GB, ruang bebas 15 GB dan margin 2 GB | Tampil kebutuhan sedikitnya 20 GB dan lalu lintas dasar 200 GB. Transfer ditahan tanpa menulis |
| TF09 | Setelah ruang cukup, putuskan tahap unggah dan restart | Gunakan staging yang sah, pulihkan hanya tahap kedua dan periksa offset server |
| TF10 | Hilangkan balasan final multipart di AWS, MinIO dan R2. Uji generasi GCS berubah | Rekonsiliasi sebelum retry, nol objek ganda, generasi basi ditahan dan sumber tetap tersedia bila tak pasti |
| TF11 | Pindahkan sumber lokal ke SFTP dan S3. SFTP sukses dan S3 putus pada 72% | Tampil 1 dari 2. Hanya S3 dilanjutkan. Sumber dipertahankan sampai semua bukti dan syarat akhir terpenuhi |
| TF12 | Jeda, lewatkan jadwal satu kali, batalkan saat publikasi, restart | Jeda tetap aktif, jadwal perlu diperbarui dan hasil diperiksa sebelum menyatakan batal. Batas arah dan koneksi terjaga |
| TF13 | BTFS hendak memindahkan, menimpa atau mengganti nama file yang sedang dipakai BDSM | Seluruh mutasi berkonflik ditahan, termasuk setelah crash. Tampilkan tunggu atau Salin aman. Setelah reservasi sah dilepas, periksa ulang |
| TF14 | Ubah akun dan tujuan profil setelah pekerjaan dibuat | Rencana lama tidak berpindah tujuan. Peluncuran baru meminta pratinjau dan izin yang sesuai |
| TF15 | Daftar bucket berhalaman, key nol byte, versi lama dan rename tak didukung | Tidak ada data terlewat, objek salah klasifikasi atau hapus terselubung |
| TF16 | Bandingkan dua folder dengan nama dan ukuran sama tetapi isi berbeda | Tanpa bukti hasil hanya kandidat. Pemeriksaan isi mendeteksi perbedaan. Tidak ada mutasi |
| TF17 | Putuskan akun dan ekspor diagnostik setelah notifikasi gagal sebagian | Notifikasi menuju item benar. Tidak ada rahasia. Pengosongan riwayat mempertahankan hasil akhir |
| TF18 | Migrasi gagal, disk penuh, staging rusak, volume salah atau sumber diganti saat retensi | Tahan pekerjaan yang terdampak dan pertahankan file pengganti. Jangan membersihkan otomatis tanpa bukti |
| TF19 | Uji keyboard, pembaca layar, kedua tema, beban dan 50 interupsi | Ambang bagian 10 terpenuhi dan seluruh operasi penting tersedia tanpa mouse |
| TF20 | Update folder dengan item ekstra di tujuan | Tambah atau perbarui hanya item yang disetujui. Item ekstra tetap ada |
| TF21 | Koneksi sumber Mirror terputus di tengah daftar atau sebelum hapus pertama | Simulasi tidak sah dan nol penghapusan baru. Tidak dianggap kosong |
| TF22 | Mirror sumber sah kosong, atau usulan 51 penghapusan dari 1.000 item | Kedua skenario memblokir tahap hapus. Tidak ada pemecahan otomatis untuk melewati batas |
| TF23 | Mirror 10 dari 1.000 item, konfirmasi lalu ubah sumber atau putuskan saat hapus | Perubahan membatalkan izin. Hentikan permintaan baru, periksa yang telanjur dikirim dan catat hasil parsial |
| TF24 | Watcher menerima event ganda pada file yang masih ditulis, lalu offline 72 jam | Tunggu stabil, satu pekerjaan per revisi dan tidak ada siklus atau penumpukan eksekusi |
| TF25 | Dua sisi mengubah file yang sama, atau satu menghapus sementara yang lain mengubah | Konflik ditampilkan dan tidak ada versi yang hilang otomatis |
| TF26 | CLI meminta operasi produksi tanpa izin dalam mode noninteraktif | Tolak dengan alasan dan kode keluar terstruktur, tanpa mutasi |
| TF27 | Hilangkan balasan penerimaan agent, lalu buktikan penerimaan dan matikan laptop | Hanya satu eksekutor. Pekerjaan mandiri yang diterima berlanjut di agent dan hasil dipulihkan setelah tersambung |

**Gerbang teknis.** B01 menguji daftar Blood UI, B02 menguji SQLite dan migrasi worker, B03 menguji adapter transfer dan pembatalan, B04 mewajibkan multipart pada AWS, MinIO dan R2, B05 menguji distribusi BTFS mandiri. Ikuti definisi bersama di [PRD BTE](./PRD-BTE.md). Uji GCS tambahan melalui BTE-020. Tidak ada host Chromium dalam paket BTFS. Catat versi tepat BTE serta adapter di paket dan diagnostik. Setiap perubahan BTE perlu regresi kedua aplikasi.

Tahan rilis jika satu kebutuhan P0 belum lulus, ada kesalahan integritas, mutasi tanpa persetujuan, rahasia terekspos, hasil tidak pasti diulang tanpa pemeriksaan, atau uji isolasi gagal. Setiap perubahan sasaran kinerja harus ditinjau dengan hasil ukur. Fitur P1 dan P2 tetap nonaktif hingga kriteria masing-masing terpenuhi.

## 12. Risiko, keputusan terbuka dan rujukan

| Risiko atau keputusan | Rekomendasi dan konsekuensi |
|---|---|
| Luasnya kualifikasi P0 | Pertahankan GCS, MinIO dan R2 sebagai target BTFS. Bila salah satu gagal, tinjau prioritas secara eksplisit sebelum merilis |
| Staging memerlukan ruang dan akses ke isi privat | Satu file aktif secara default, margin awal diusulkan 2 GB, direktori privat dan penolakan jika pengguna melarang staging. Ukur kapasitas dan kebijakan retensi |
| Perubahan di luar dua aplikasi | Gunakan prasyarat dan kontrol eksklusif. Bila tidak cukup, sediakan Salin saja. Jangan mengandalkan kunci lokal untuk menjamin seluruh jaringan |
| Risiko penghapusan massal | Tinjau ambang Mirror 100 file dan 5%, blokir sumber kosong dan wajibkan persetujuan ulang. Validasi pada kumpulan kecil maupun besar sebelum P1 |
| Kematangan platform dan biaya | Uji macOS Apple Silicon, keystore, backend native, kuota jaringan dan retensi riwayat 90 hari. Linux dan Windows menunggu bukti tersendiri |
| Kepercayaan terhadap agent | Tunda aktivasi sampai kepemilikan tunggal, izin, pencabutan akses dan pemulihan pekerjaan jarak jauh terbukti |

Rujukan primer ditinjau 28 Desember 2026. [FileZilla Pro](https://filezillapro.com/filezilla-pro/), [bookmark](https://filezillapro.com/docs/v3/getting-started/bookmark-a-directory/), [perbandingan](https://filezillapro.com/docs/v3/features-v3/local-remote-files/) dan [sinkronisasi](https://filezillapro.com/docs/v3/advanced/file-synchronization/) menjadi referensi kebutuhan pengguna. Kebijakan dan pengalaman BTFS merupakan rancangan produk sendiri.

Untuk kualifikasi cloud, lihat [S3 multipart](https://docs.aws.amazon.com/AmazonS3/latest/userguide/mpuoverview.html), [R2 S3 API](https://developers.cloudflare.com/r2/api/s3/api/), [GCS resumable](https://docs.cloud.google.com/storage/docs/resumable-uploads), [GCS preconditions](https://docs.cloud.google.com/storage/docs/request-preconditions) dan [GCS rewrite](https://docs.cloud.google.com/storage/docs/json_api/v1/objects/rewrite). Matriks kemampuan lintas provider, stack dan pemulihan normatif tersedia di [PRD BTE](./PRD-BTE.md).
