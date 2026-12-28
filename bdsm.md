# Blood Download Site Manager (BDSM)

**PRD 1.1 · Draf untuk peninjauan · 28 Desember 2026**  
Aplikasi desktop · Antarmuka awal Bahasa Indonesia · Monorepo `blood-transfer`  
Kontrak bersama [Blood Transfer Engine](./PRD-BTE.md) · Aplikasi terpisah [Blood Transfer File Service](./PRD-BTFS.md)

## 1. Manfaat dan ukuran keberhasilan

BDSM membantu pengguna mengunduh file besar dari tautan publik atau akun yang diizinkan, menyambung pekerjaan yang terputus, lalu mengirim hasilnya ke satu atau beberapa tempat. Pengguna dapat meninggalkan jendela utama tanpa kehilangan kendali atas file dan akun yang digunakan.

**Satu baris file menjawab tiga pertanyaan.** Apakah unduhan sudah lengkap, ke mana file berhasil dikirim, dan apa yang akan terjadi pada salinan lokal? Ketiganya mempunyai status sendiri. Kegagalan mengirim tidak mengubah unduhan yang telah sah menjadi gagal.

| Pengguna | Kesulitan | Hasil yang ditargetkan |
|---|---|---|
| Pengguna desktop | Banyak unduhan, status dan sisa waktu sulit dipantau | Temukan pekerjaan bermasalah dan akses tindakan pemulihan dari satu jendela, termasuk dengan keyboard |
| Pemilik akun Site | Tautan kedaluwarsa saat file hampir selesai | Untuk revisi dan rentang yang terbukti sama, ambil hanya byte yang kurang. Nol campuran revisi pada seluruh uji |
| Pengelola NAS atau server | Satu tujuan gagal setelah tujuan lain selesai | Ulangi hanya tujuan yang tertunda. Nol unggah ulang ke tujuan yang berhasil pada uji gangguan |
| Pengelola arsip | Ingin mengosongkan disk tanpa kehilangan data | Nol hapus tanpa bukti, nol pengiriman privat tanpa persetujuan, riwayat tetap menunjukkan lokasi final |

**Contoh penerimaan.** `backup-28.zip` dari Dropbox Kantor berukuran 100 GB. Setelah 78 GB persisten, laptop mati dan tautan kedaluwarsa. Bila akun, revisi dan rentang sah, BDSM mengambil sisa 22 GB. Setelah lolos verifikasi, aturan Arsip Kantor mengirim ke NAS melalui SFTP dan ke S3. SFTP berhasil dan S3 terputus pada 72%. Baris menampilkan **Unduhan selesai · 1 dari 2 tujuan berhasil · Lokal disimpan**. Setelah restart, hanya S3 yang dilanjutkan. Pada mode Pindahkan, penghapusan lokal masih memerlukan pemeriksaan akhir.

## 2. Batas produk dan prioritas

BDSM memiliki HTTP/HTTPS, segmentasi, file kerja, kredensial Site, resolver tautan, interaksi browser, aturan, pilihan tujuan, UX dan notifikasi. **Batas serah terima P0 adalah file lokal final yang sudah tervalidasi.** BTE menangani pengiriman, checkpoint per tujuan, verifikasi, konflik dan keputusan pembersihan sesuai izin. Tidak ada kebutuhan memasang BTFS atau menghubungi server pusat.

BDSM tidak menghapus file dari situs asal, menjalankan skrip situs pihak ketiga, menyediakan penyimpanan awan, atau melakukan sinkronisasi dua arah. Tidak ada transfer ke tujuan akhir selama file web masih parsial. Ikon Site menandai asal file dan tidak menjanjikan integrasi resmi atau hak ekspor media.

P0 wajib untuk rilis pertama. P1 merupakan tahap berikutnya dan P2 pengembangan lanjutan. Setiap baris berikut mempunyai hasil uji tersendiri. AT mengacu pada skenario di bagian 10, B pada uji kelayakan di bagian 9. Seluruh angka dan kasus merupakan **target uji yang belum dijalankan**.

| ID | Prioritas | Kebutuhan dan kontrak terkait | Hasil penerimaan |
|---|---|---|---|
| BDSM-001 | P0 | Desktop Blood UI, worker Blood Lang mandiri dan SQLite 3. BTE-001, BTE-019 | Dua peluncuran menghasilkan satu worker. Tutup UI, keluar penuh dan restart sesuai pilihan. AT17 dan B05 |
| BDSM-002 | P0 | Jendela compact, navigasi, daftar virtual, tema dan aksesibilitas | AT01, B01 dan seluruh pengukuran UI di bagian 4 lulus pada kedua tema |
| BDSM-003 | P0 | Tambah satu atau banyak URL HTTP/HTTPS, dari Site atau ekstensi, dengan pratinjau dan opsi per file | Tiga masukan termasuk satu URL tidak sah menghasilkan dua kandidat valid dan alasan penolakan yang dapat diperbaiki tanpa mengulang input |
| BDSM-004 | P0 | Segmentasi dinamis, offset 64-bit dan laju terukur | AT02, AT03 dan B03. Server tanpa Range memakai satu aliran. Segmen aktif tidak bertumpuk |
| BDSM-005 | P0 | Validasi versi, resume dan pembaruan tautan | AT04–AT06. Uji juga 416 dan 206 dengan batas salah. Tidak ada byte yang salah ditambahkan |
| BDSM-006 | P0 | Kendali massal, jadwal, disk, volume, jaringan dan checkpoint unduhan | AT03, AT15–AT17. Jeda manual bertahan dan batal menawarkan penyimpanan parsial |
| BDSM-007 | P0 | Verifikasi, publikasi file final dan evaluasi otomasi sekali per generasi. BTE-002, BTE-004, BTE-017 | File kurang satu segmen atau checksum salah menghasilkan nol rencana. Crash sesudah rename tetap menghasilkan satu evaluasi |
| BDSM-008 | P0 | Site Manager multiakun, Dropbox, pembaruan akses dan putus akun | AT04, AT05, AT18. Dua akun dalam domain sama tidak saling menggantikan. Sepuluh pekerjaan satu akun meminta satu autentikasi bersama |
| BDSM-009 | P0 | Ekstensi Chromium, Native Messaging dan bantuan manual | AT06 dan B05. Host hilang, pesan ganda atau kandidat ambigu tidak menghilangkan unduhan browser atau memulai dua pekerjaan |
| BDSM-010 | P0 | Tujuan, uji koneksi dan riwayat. BTE-003, BTE-006, BTE-018 | AT08, AT10, AT16 dan B04. Hasil uji membedakan daftar, tulis, baca balik dan resume untuk setiap protokol |
| BDSM-011 | P0 | Transfer manual, banyak tujuan dan retry terpilih. BTE-004 hingga BTE-009, BTE-015 | AT08–AT10. Kegagalan tujuan tidak meminta sumber HTTP lagi. Status setiap tujuan dan hasil unduhan tetap terlihat |
| BDSM-012 | P0 | Tiga mode, konflik nama dan pembersihan aman. BTE-012 hingga BTE-017 | AT09–AT14. Waktu retensi terlihat dan dapat dibatalkan. File pengganti atau yang dipakai aplikasi lain tidak disentuh |
| BDSM-013 | P0 | Aturan otomatis berversi dan persetujuan sumber serta tujuan. BTE-004 | AT04, AT07 dan AT15. Tidak ada pengiriman historis atau privat tanpa izin. Tujuan ganda digabung sekali |
| BDSM-014 | P0 | Antrean persisten, jadwal dan batas laju untuk unduhan serta pengiriman. BTE-010, BTE-011 | AT15 dan AT17. Dengan pengaturan awal, maksimal tiga unduhan dan dua pengiriman. Batas arah diuji terpisah |
| BDSM-015 | P0 | Privasi, diagnostik, IPC dan isolasi penyimpanan. BTE-017, BTE-019 | AT07, AT16, AT18 dan B02. Pesan ekstensi tidak sah ditolak. Penghapusan riwayat tidak menghapus file |
| BDSM-016 | P0 | Kinerja, status pemulihan, notifikasi dan distribusi | Seluruh ambang bagian 9 tercapai, B01–B05 lulus dan tindakan dari notifikasi membuka baris yang benar |
| BDSM-017 | P1 | Linux, Windows, Firefox dan evaluasi Safari | Kualifikasi per OS dan browser dengan paket, izin, pemulihan dan aksesibilitas masing-masing sebelum aktivasi |
| BDSM-018 | P1 | Integrasi Site MEGA, Google Drive dan OneDrive. Tujuan GCS, Drive, OneDrive, Dropbox, WebDAV dan SMB langsung | Hanya layanan yang lulus uji akun dan kapabilitas per arah yang muncul. GCS bergantung BTE-020, tujuan lain BTE-023 |
| BDSM-019 | P2 | Transfer antarperangkat, pemantau folder, tujuan Azure Blob dan MEGA, kompresi, enkripsi sisi klien serta pengiriman dengan buffer lokal terbatas | Evaluasi kepercayaan perangkat, duplikasi pemicu, pemulihan, identitas hasil transformasi dan pengelolaan kunci sebelum mengubah batas serah terima P0 |

Pemisahan peran menjelaskan dua perbedaan prioritas. Dropbox merupakan **sumber Site P0** dan baru diusulkan sebagai tujuan P1. GCS lebih awal di BTFS karena aplikasi itu menjelajah object storage. Dukungan BTE tidak otomatis mengaktifkan menu BDSM. Usulan CLI dan agent berada pada BTFS. Penjadwalan unduhan tetap berjalan di worker BDSM.

## 3. Perjalanan pengguna

```mermaid
flowchart TD
  A["URL, Site atau browser"] --> B["Tinjau file dan tujuan"]
  B --> C["Unduh ke file kerja"]
  C --> D{"Akses dan versi sah?"}
  D -->|Perlu akses| E["Hubungkan akun atau perbarui tautan"]
  E --> D
  D -->|Berubah| F["Pertahankan parsial dan tawarkan versi baru"]
  D -->|Sah| G{"Lengkap dan lolos verifikasi?"}
  G -->|Belum lengkap| C
  G -->|Isi gagal| H["Tahan file dan periksa sumber"]
  G -->|Ya| I["Publikasikan file lokal"]
  I --> J{"Ada rencana yang diizinkan?"}
  J -->|Tidak| K["Simpan lokal"]
  J -->|Ya| L["BTE mengirim per tujuan"]
  L --> M["Tampilkan hasil dan keputusan lokal"]
```

1. Pilih **Unduhan baru**. Tinjau nama, ukuran atau label belum diketahui, sumber, akun, folder, kategori, tag, prioritas, waktu dan rencana pengiriman. Untuk tautan ganda, tampilkan pekerjaan yang sudah ada dan minta pilihan sebelum membuat salinan baru.
2. Tetapkan **Ikuti aturan**, **Tanpa transfer** atau **Tujuan khusus**. Pilihan terakhir menggantikan aturan untuk file itu. Pengguna bisa mengubah folder dan nama sebelum mulai.
3. Selama unduhan, buka detail sebaris untuk melihat segmen, alasan jeda atau tindakan pemulihan. Aksi massal menampilkan jumlah pilihan yang sah dan jumlah yang dilewati beserta alasan.
4. Setelah verifikasi, buka lokasi lokal atau pilih **Transfer ke…**. Tampilkan ringkasan biaya dan konflik. Setelah pengiriman, tunjukkan hasil tiap tujuan dan salinan lokal. Sesudah dipindahkan, **Buka lokasi** menawarkan tujuan terverifikasi yang tersedia.

| Keadaan | Informasi dan tindakan di baris file |
|---|---|
| Antre, mengunduh, memverifikasi | Tahap, byte unik, kecepatan dan ETA jika tersedia. Jeda, lanjutkan atau batalkan sesuai tahap |
| Memperbarui tautan, menunggu browser, perlu login | Akun yang diperlukan dan satu tombol yang sesuai. Pekerjaan lain terus berjalan |
| Versi belum terverifikasi atau file berubah | Tahan bagian lama. Perbarui tautan atau unduh versi baru terpisah |
| Disk penuh, volume hilang atau jaringan terputus | Tampilkan kebutuhan ruang, identitas volume atau waktu percobaan berikut. Periksa ulang sebelum melanjutkan |
| Unduhan selesai, tujuan gagal sebagian | Jumlah berhasil dari total wajib. Tampilkan **Ulangi yang gagal**, **Periksa hasil** atau **Verifikasi** sesuai kepastian efek |
| Salinan lokal | Disimpan, menunggu bukti, retensi sampai waktu tertentu, siap dihapus, gagal dihapus atau sudah dipindahkan. Sediakan pembatalan retensi atau ulangi hapus |

## 4. Acuan jendela compact

Pertahankan desain terakhir dari acuan visual dan PRD v1.0. Tambahan menu Transfer, Tujuan, Otomasi dan statistik dua arah memakai ritme visual yang sama. Gunakan satu jendela utama. Formulir, pengaturan dan detail muncul di panel internal. Login interaktif membuka browser sistem.

| Area | Ketentuan yang diperiksa |
|---|---|
| Bingkai | Sidebar dapat dilipat tanpa logo atau nama aplikasi besar. Tombol toggle berlabel sejajar dengan kontrol jendela. Inset panel 10–12 pt dan radius 14–18 pt. Tidak ada garis di atas Pengaturan |
| Header | Judul di kiri. Cari, Jeda semua dan tombol utama di kanan. Padding kiri dan kanan simetris, titik tengah ikon dan kontrol sejajar. Tombol utama menjadi **Unduhan baru** atau **Transfer baru** sesuai halaman |
| Statistik | Unduh biru dan kirim hijau, masing-masing dengan panah dan teks, grafik 60 detik, jumlah aktif dan sisa data. Tampilkan jumlah file yang ukurannya belum diketahui |
| Daftar | Tinggi awal baris 32–36 pt, teks sistem 13 pt, nama berbobot medium, angka tabular dan ikon konsisten. Nama, ukuran, progres, kecepatan, sisa waktu, tindakan. Dahulukan nama dan progres pada lebar sempit |
| Detail | Chevron membuka sumber, akun, lokasi kerja, segmen dan koneksi, kemampuan resume, tiap tujuan, bukti verifikasi dan pemulihan tanpa menutupi daftar |
| Footer | Status koneksi, ruang volume kerja dan pintasan ke semua pekerjaan yang perlu tindakan. Jumlah sesuai filter kesalahan |
| Aksesibilitas | Mode terang dan gelap, navigasi keyboard penuh, fokus terlihat, label ikon, pembaca layar, kontras teks normal minimal 4,5 banding 1, pembesaran teks dan kurangi gerakan. Perbesar tinggi baris saat teks membesar |

**Navigasi yang disimpan.** Ingat pilihan dan keadaan lipat tiap kelompok. Ketika sidebar disembunyikan, kontrol keyboard dan label tetap tersedia.

| Kelompok | Isi dan tindakan |
|---|---|
| Unduhan | Semua, Mengunduh, Antrean, Dijeda, Selesai, Perlu tindakan |
| Transfer | Semua, Mengirim, Menunggu, Gagal, Selesai. Satu induk per file, detail per tujuan |
| Kategori | Dokumen, Video, Aplikasi, Arsip, Lainnya. Pengguna dapat mengubah kategori |
| Site | Ikon situs atau cadangan lokal, nama, akun, indikator akses, filter dan tambah. Gembok berarti akses akun diperlukan dan tidak menyatakan enkripsi file lokal |
| Tujuan dan Otomasi | Alias, ikon protokol, tambah, uji dan riwayat tujuan. Aturan berurutan, pratinjau serta jadwal |
| Pengaturan | Tetap di bawah. Jaringan, batas laju, folder, notifikasi, privasi, tampilan dan perilaku latar |

**Anggaran render.** Progres maksimal 5 kali per detik, grafik dan laju 2 kali per detik, ETA 1 kali per detik. Simpan 120 sampel untuk 60 detik. Render hanya baris terlihat dan hentikan grafik saat tersembunyi. Status penting dikirim segera. Saat diam, jangan melakukan polling semua tujuan. Notifikasi opt-in menggabungkan kejadian berulang, menyembunyikan detail privat dan membuka item yang relevan.

## 5. Download Manager dan keputusan resume

BDSM membedakan identitas isi dari alamat akses yang bisa kedaluwarsa. Simpan ID file dan revisi provider, atau validator HTTP kuat untuk sumber serta representasi yang sama. Nama, panjang, tanggal, ETag lemah atau ETag dari dua asal yang tidak berhubungan tidak membuktikan bahwa isi sama. Pertahankan representasi yang konsisten termasuk encoding. Bila tidak dapat dibuktikan, tawarkan **Unduh ulang diperlukan** dengan file kerja baru setelah persetujuan.

**Segmentasi.** Uji permintaan rentang nyata sebelum membagi pekerjaan. Bagi hanya bila identitas revisi yang sama dapat dibuktikan untuk semua segmen, sekalipun respons 206 valid. Mulai dengan dua koneksi jika layak, naik bertahap sampai delapan per file, delapan per host dan 16 global untuk unduhan. Jangan menambah koneksi jika laju tidak membaik. Bagi sisa rentang terpanjang tanpa tumpang tindih. Catat rentang setengah terbuka dengan offset 64-bit. Ukuran file yang dialokasikan di disk tidak menentukan progres.

| Respons atau gangguan | Keputusan aplikasi |
|---|---|
| 206 Partial Content | Cocokkan revisi, representasi, batas Content-Range, panjang aktual dan total. Gunakan If-Range dengan validator kuat yang sah bila tersedia. Tolak respons yang memotong atau melampaui bagian |
| 200 atas permintaan Range | Unduhan baru dapat memakai satu aliran yang sah. Untuk resume, jangan menambahkan isi ke parsial. Simpan progres lama dan tawarkan mulai baru |
| 416 | Periksa ulang revisi dan total. Hanya nyatakan lengkap jika gabungan rentang mencakup seluruh file dan verifikasi lulus. Jika tidak, tahan |
| 401, 403, 404, redirect atau halaman login | Bedakan akses kedaluwarsa, izin ditolak dan file hilang. Konfirmasi lewat Site atau bantuan browser. Jangan menyimpan halaman autentikasi sebagai hasil yang diharapkan |
| 429, 503, timeout atau koneksi terputus | Hormati Retry-After, kurangi konkurensi dan lakukan maksimal lima retry otomatis dengan jeda bertambah dan variasi acak. Menunggu jaringan, waktu atau login tidak menghabiskan kuota |
| Ukuran tidak diketahui atau tidak ada validator kuat | Izinkan aliran baru tanpa persentase. Periksa akhir respons yang sah. Tanpa bukti kesinambungan, putus berarti perlu mulai baru, tanpa menimpa parsial lama |
| Disk penuh, akses direktori hilang, sleep atau volume dilepas | Hentikan aman. Saat pulih, periksa ulang identitas volume, izin, rentang dan versi. Jangan membuat direktori lokal pengganti NAS |

**Kendali pengguna.** Jeda, lanjut, batal, ubah urutan, retry, batas per file dan massal berlaku pada pilihan yang ditampilkan. Jeda manual bertahan saat restart. Batal menawarkan simpan atau bersihkan bagian milik aplikasi. Hapus riwayat dan hapus file adalah tindakan terpisah.

**Publikasi lokal.** Flush file sementara sebelum memajukan checkpoint, dengan sasaran setiap dua detik atau 16 MiB perubahan, mana lebih dahulu. Gabungkan tulis metadata. Periksa seluruh rentang, ukuran jika diketahui, checksum resmi bila tersedia dan sidik isi lokal. Gunakan algoritme provider yang tepat, termasuk content hash khusus Dropbox. Untuk sumber tanpa checksum resmi, bedakan bukti kelengkapan transport dari konfirmasi independen penerbit. Terapkan penanda asal OS bila tersedia dan jangan menjalankan hasil otomatis.

Rekam niat, lindungi identitas dan slot nama, lalu publikasikan tanpa menimpa file lain. Dalam satu transaksi lokal, tandai hasil selesai, simpan generasi artefak dan jadwalkan evaluasi pilihan transfer. Setelah crash, cocokkan nama sementara, akhir dan bukti isi sebelum mengulangi salah satu langkah. Pertahankan reservasi hingga semua kebutuhan aktif, jeda atau retensi terselesaikan. Jika BTFS meminta pindah saat itu, tampilkan bahwa file sedang digunakan. Tidak perlu membuka BTFS.

## 6. Site Manager, akun dan ekstensi

| Peran | Data dan pengalaman |
|---|---|
| Site | Nama, domain, ikon, integrasi resmi atau bantuan browser, status dan batas koneksi. Mendaftarkan domain tidak menciptakan kemampuan login |
| Akun | Alias, ID provider dan referensi rahasia terpisah. Pengguna menetapkan akun untuk setiap file. Kegagalan tidak pernah mengalihkan pekerjaan ke akun lain |
| Dropbox sebagai usulan integrasi pertama | Login resmi di browser sistem menggunakan OAuth aplikasi native dan PKCE. Tampilkan file yang diizinkan, pilih satu atau banyak, simpan ID dan revisi. Perbarui akses hanya dalam izin yang diberikan |
| Bantuan tanpa API | **Buka halaman sumber** membawa pengguna ke halaman yang relevan. Sesi browser aktif dapat digunakan di browser. Pilih **Perbarui tautan** atau masukkan tautan sah secara manual |
| Pemulihan bersama | Satu autentikasi ulang per akun yang membutuhkan. Validasi setiap file secara terpisah. Jangan membagikan tautan file pertama kepada seluruh antrean |
| Putuskan akun | Hentikan pembaruan, hapus akses tersimpan dan tawarkan pencabutan izin resmi. Tahan operasi yang memerlukan akun itu, pertahankan file lokal dan minta penyambungan ulang akun yang sesuai |

**Alur Chromium.** Usulan ekstensi TypeScript yang didistribusikan sebagai JavaScript Manifest V3 dengan Native Messaging. Host berasal dari paket BDSM. Pengguna tidak memerlukan Node.js.

1. Pengguna memilih **Unduh dengan BDSM** atau **Gunakan untuk melanjutkan**. Pengambilalihan global mati secara default. Minta izin sesuai tindakan dan browser yang didukung.
2. Ekstensi mengirim ID permintaan dan metadata minimum ke host yang menerima ID ekstensi terdaftar. Worker memvalidasi sumber pesan, versi, jenis, ukuran dan pengguna OS. Ekstensi tidak dapat menambah tujuan, memicu hapus atau mengubah aturan secara diam-diam.
3. Cocokkan tautan yang bisa diakses secara mandiri dengan file, akun dan revisi. Jika ada beberapa kandidat, pengguna memilih pekerjaan. Pilihan ini tetap memerlukan validasi. Permintaan berulang mengembalikan penerimaan yang sama.
4. Untuk pengalihan dari browser, tunggu penerimaan persisten dan kepastian akses sebelum meminta penghentian unduhan browser. Periksa apakah browser telah selesai saat proses berlangsung. Jika kepemilikan belum jelas, tahan pekerjaan BDSM dan tawarkan pilihan. Bila host tidak tersedia, browser tetap menangani unduhan.
5. Jika akses hanya ada di sesi browser, lanjutkan di browser. Bila browser tertutup, hanya pekerjaan terkait menjadi **Menunggu browser**. MFA dan perintah interaktif dilakukan pengguna. Jangan mengekspor cookie, kata sandi, token sesi atau isi halaman privat.

Tidak ada janji mengenali semua tombol pada setiap situs. MEGA memerlukan evaluasi SDK resmi. Untuk YouTube dan layanan media, gunakan hanya alur ekspor yang mendapat izin eksplisit dari layanan. Tidak ada pengunduh media generik untuk situs yang tidak mengizinkannya.

## 7. Transfer Manager dan otomasi

**Manual.** Pilih satu atau beberapa hasil selesai. Periksa kembali lokasi, generasi dan sidik isi. Tampilkan tujuan, akun tujuan, folder akhir, nama konflik, rute, perkiraan byte termasuk kemungkinan baca balik, biaya data dan keputusan sumber sebelum konfirmasi. Satu permintaan baru memperoleh ID sendiri. Pengulangan karena pengiriman pesan ganda memakai ID semula. Jika file lokal sudah tidak tersedia, tunjukkan hasil akhir dan cara memilih file yang benar. Jangan memulai unduhan ulang otomatis.

**Profil.** Nama unik, jenis, akar, versi, referensi akun, batas koneksi, batas laju dan kebijakan konflik. Uji baca, daftar, tulis, resume, verifikasi dan pembersihan secara terpisah. Uji tulis memerlukan persetujuan, memakai objek sementara unik dan menampilkan hasil pembersihan. Daftar berikut adalah target P0.

| Tujuan | Pengaturan dan batas yang terlihat |
|---|---|
| Folder lokal, disk eksternal, volume jaringan | Akar dan identitas volume. Tahan bila volume berbeda, path sama dengan sumber atau menembus batas direktori |
| FTP dan FTPS | Host, port, mode pasif, direktori, akun dan TLS. FTP biasa perlu persetujuan setelah peringatan. FTPS melindungi kontrol dan data tanpa turun otomatis ke FTP |
| SFTP | Host, port, pengguna, direktori, kunci atau metode yang sah. Periksa host key. Perubahan memerlukan verifikasi. Resume hanya bila prefiks dan revisi dapat dibuktikan |
| Amazon S3 | Region, bucket, prefix, kredensial sementara dan kebijakan checksum. Tampilkan progres multipart dan fase pemeriksaan bila hasil akhir belum pasti |
| S3-compatible | Endpoint HTTPS, region, bucket, prefix dan gaya alamat. Usulan gerbang BDSM memakai MinIO sebagai pasangan uji AWS. Klaim R2 menunggu uji paket BDSM tersendiri |

**Konflik dan mode.** Default **Salin** dan nama baru, misalnya `laporan (1).pdf`. Tawarkan tanya, lewati, bandingkan isi, atau timpa dengan persetujuan dan jaminan aman. Nama dibekukan oleh BTE. Semua tujuan yang disetujui wajib. **Pindahkan** mengajukan hapus lokal sesudah seluruh hasil final terbukti, sumber identik dan tidak dibutuhkan pekerjaan lain. **Salin dengan retensi** menawarkan 1 jam, 24 jam, 7 hari atau durasi khusus sejak verifikasi terakhir. Tampilkan tenggat serta **Batalkan penghapusan**. Kegagalan verifikasi, tujuan dilewati, batal, sumber berubah, file dipakai atau komitmen Salin lain mempertahankan sumber. Ukuran atau ETag multipart saja tidak cukup. Tawarkan baca balik dengan perkiraan biaya. Ulangi hapus tidak mengulang unggah.

### Aturan yang dapat diprediksi

| Langkah | Kebijakan P0 |
|---|---|
| Pemicu | Evaluasi hanya generasi file yang baru selesai dan tervalidasi. Aturan baru tidak mengambil riwayat tanpa pilihan dan konfirmasi eksplisit |
| Pencocokan | Semua atau salah satu dari Site, akun, kategori, ekstensi, ukuran, pola nama, folder, tag dan waktu selesai. Nilai tak diketahui tidak dianggap cocok untuk syarat yang memerlukannya |
| Privasi | File berakun memerlukan pilihan manual atau persetujuan eksplisit yang mengikat Site, akun dan setiap tujuan. Syarat ini mengungguli pencocokan “salah satu”. Perlakukan tautan bertanda tangan atau asal browser dengan status akses yang tidak pasti sebagai privat. Jika identitas akun belum terbukti, hanya izinkan pilihan manual eksplisit. Aturan PDF umum tidak cukup |
| Urutan | Angka kecil lebih dahulu. Berhenti pada kecocokan pertama kecuali pengguna memilih lanjut. Gabungkan tujuan unik. Jika mode atau retensi bertentangan, simpan lokal dan minta keputusan sebelum meneruskan |
| Pratinjau | Tampilkan aturan cocok dan yang terhalang, akun, nama akhir, konflik, jadwal dan waktu hapus atau dasar perhitungannya. Tanpa kecocokan, simpan lokal tanpa rencana |
| Pembekuan | Satu keputusan otomatis per generasi, termasuk keputusan tanpa pengiriman. Bekukan versi aturan, tujuan, akun dan nama. Endpoint atau akun berubah menahan rencana lama untuk persetujuan baru |
| Eksekusi | Jaringan dan baterai menentukan kelayakan. Simpan waktu UTC serta zona pilihan. Saat lewat jendela, tunggu jendela sah berikut. Jeda manual selalu menang |

| Urutan | Contoh kondisi | Tindakan yang diharapkan |
|---|---|---|
| 10 | Dropbox Kantor dan `backup-*.zip` dengan izin eksplisit ke kedua tujuan | NAS Kantor dan S3 Arsip, pukul 22.00–06.00 Asia/Jakarta. Retensi tujuh hari sejak verifikasi terakhir |
| 20 | Video publik lebih dari 2 GB | Pindahkan ke NAS Rumah saat jaringan rumah tersedia dan hanya setelah bukti akhir |
| 30 | PDF publik bertag Proyek | Salin segera ke SFTP Proyek |

Template `{site}/{year}/{month}/{category}/{filename}` dapat menghasilkan `dropbox.com/2026/12/Arsip/backup-28.zip` menggunakan waktu selesai unduhan di zona aturan. Bersihkan nama menurut tujuan. Tolak komponen yang keluar dari akar dan periksa symlink sebelum publikasi.

**Batas awal.** Tiga unduhan dan dua pengiriman aktif, maksimal dua pengiriman per tujuan. Batas unduh dan unggah terpisah, global serta per file, dengan opsi mengutamakan unduhan dan menahan pengiriman pada koneksi berbayar. Worker BDSM memperhitungkan pemakaian BTE termasuk baca balik. Batas tidak mencakup worker BTFS.

## 8. Data, ketahanan dan privasi

| Kelompok data di `bdsm.sqlite` | Isi dan batas |
|---|---|
| Site, akun, tujuan | Domain, alias, mode, versi profil, kemampuan dan referensi rahasia. Hak baca Site tidak memberikan hak tulis tujuan |
| Unduhan dan segmen | ID, akun, revisi, validator, representasi, ukuran, path kerja, rentang persisten dan alasan penundaan. Tautan akses sementara dilindungi atau diminta ulang |
| Artefak dan aturan | Lokasi final, identitas volume, generasi, sidik isi, versi aturan dan hasil evaluasi unik per generasi |
| Rencana, tujuan, bagian dan pekerjaan | Snapshot BTE, versi keadaan, pemilik, batas penguasaan, percobaan berikut, sesi terlindungi, bukti dan pembersihan |
| Riwayat dan peristiwa | Waktu, sumber tersamarkan, ukuran, alias tujuan, lokasi final, hasil verifikasi dan alasan. Hapus riwayat tidak menghapus file dan tidak membuang bukti yang masih diperlukan |

Worker menjadi penulis tunggal melalui SQLite 3 lokal, WAL, foreign keys aktif, transaksi singkat dan `synchronous=FULL`. Batasi pertumbuhan WAL. File kerja tetap di filesystem. UI dan host berbicara melalui IPC lokal berversi dan menerima perubahan ringkas. Gunakan cadangan konsisten sebelum migrasi. Hentikan mutasi saat migrasi gagal. Setelah pulih, cocokkan file, operasi eksternal, reservasi dan pekerjaan tertunda sebelum melanjutkan.

Tutup jendela mempertahankan pekerjaan saat mode latar aktif. Bila mode itu mati, tawarkan keluar tertib. **Keluar sepenuhnya** menyimpan progres dan menghentikan worker. Mulai saat login OS hanya jika dipilih. Tidak ada transfer lokal saat komputer mati. Jangan membuka penulis kedua atau memakai database dan kredensial BTFS. Pembaruan paket mencatat versi BTE yang dibundel dan memeriksa kompatibilitas sesuai BTE-001.

Rahasia disimpan di Keychain pada macOS, dengan Credential Manager dan Secret Service sebagai kandidat platform berikutnya. Bila tidak tersedia, gunakan sesi sementara atau minta login lagi. Tolak sertifikat tidak sah dan perubahan host key, jangan membawa kredensial lintas origin, serta beri peringatan untuk HTTP tanpa perlindungan. Telemetri eksternal mati secara default. Pengguna meninjau diagnostik tersamarkan sebelum ekspor. Pisahkan tindakan hapus kredensial, riwayat, bagian lokal dan file hasil.

## 9. Kelayakan dan target nonfungsional

Gunakan Mac Apple Silicon dengan RAM 16 GB, SSD lokal dan build rilis. Usulan acuan awal macOS 15+. Catat model, OS, versi compiler Blood, pustaka native, BTE, protokol dan backend. Ukur gabungan UI, worker dan host milik BDSM. CPU 100% berarti satu core. Target ini belum dibuktikan dengan benchmark.

| Beban | Ambang penerimaan |
|---|---|
| Worker tanpa UI dan tanpa pekerjaan selama 10 menit | Rata-rata CPU < 0,5% dan RSS maksimum 40 MiB |
| Jendela utama diam 10 menit | Rata-rata CPU < 1% dan RSS maksimum 120 MiB |
| Tiga unduhan dan dua unggahan, total 100 Mbit/s selama 15 menit | Rata-rata CPU < 15% dan RSS maksimum 220 MiB. Laporkan biaya verifikasi terpisah |
| Riwayat lokal 100.000 entri | Tampilan awal maksimal 2 detik. Filter dan tindakan lokal p95 maksimal 150 ms pada 100 pengulangan |
| File 100 GB | Buffer dibatasi per pekerjaan, tidak ada alokasi sebesar file. Hash pembanding dan hasil akhir sama |
| 50 interupsi terkontrol | Nol campuran versi, rentang hilang, objek ganda, penghapusan tanpa bukti dan pengiriman tanpa persetujuan |

| Uji lama | Pemilik dan bukti yang dibutuhkan | Jika gagal |
|---|---|---|
| B01 | Desktop BDSM. Gulir 100.000 entri Blood UI saat menerima pembaruan dan tutup UI selama transfer | Perbaiki virtualisasi dan penggabungan event. Tahan rilis |
| B02 | Worker BDSM dan BTE-019. Transaksi, migrasi, WAL dan pemulihan paksa | Evaluasi SQLite C API melalui FFI. Blokir mutasi yang belum aman |
| B03 | BDSM untuk HTTP paralel, pembatalan dan offset 64-bit. BTE-018 untuk FTPS dan SFTP | Isolasi callback native. Jangan melepas rilis dengan protokol P0 gagal |
| B04 | BTE-013, BTE-014, BTE-018 bersama BDSM. AWS S3 dan satu endpoint non-AWS, usulan MinIO | Uji endpoint, konflik, checksum, multipart dan pemulihan. Tahan jika salah satu target wajib gagal |
| B05 | Distribusi BDSM. Instalasi bersih, host Chromium, akses rahasia, latar, pembaruan dan uninstall | Tahan platform sampai paket mandiri dapat dipulihkan tanpa BTFS |

Blood Lang dan Blood UI merupakan keputusan produk. Kandidat jaringan adalah libcurl multi dengan TLS serta SSH terpelihara, AWS CRT untuk S3 dan FFI Blood untuk integrasi native. Status awal Blood, TLS bawaan yang belum diaudit, perubahan compiler dan dukungan Windows eksperimental membutuhkan gerbang di [PRD BTE](./PRD-BTE.md). Jangan gunakan kriptografi atau TLS bawaan Blood untuk produksi. Satu installer per platform boleh menyertakan host dan pustaka native.

## 10. Penerimaan lintas fitur

Setiap kasus P0 wajib lulus pada paket rilis. Gunakan server yang dapat dikendalikan, akun uji dan file sintetis beserta checksum independen. Rekam status akhir, byte ulang, jumlah objek, versi dan tindakan pemulihan. AT18 dipertahankan karena termasuk dalam PRD v1.0.

| ID | Kondisi dan tindakan | Hasil yang harus diamati |
|---|---|---|
| AT01 | Tiga unduhan aktif, 100.000 riwayat, buka dan tutup detail | Header simetris, ikon sejajar, keyboard dan grafik responsif, tanpa garis di atas Pengaturan |
| AT02 | Server mengabaikan Range dan mengirim 200 | Satu aliran untuk file baru. Tidak ada penambahan respons penuh ke parsial |
| AT03 | Segmen selesai tidak berurutan lalu proses putus | Pulihkan rentang persisten tanpa mengambil ulang bagian sah. Hash akhir sama |
| AT04 | Akses Dropbox kedaluwarsa pada 78 GB dari 100 GB, mode Ikuti aturan dengan satu aturan yang sesuai dan disetujui | Revisi sama dan rentang sah mengambil 22 GB tersisa. Satu rencana otomatis terbentuk |
| AT05 | Nama dan ukuran sama, tetapi revisi berubah | Pertahankan parsial, tahan resume, tawarkan versi baru terpisah. Nol transfer parsial |
| AT06 | Site tanpa API, browser tertutup dan perlu MFA | Tunggu bantuan. Lanjut setelah tautan sah dan identitas terbukti. Jika hanya sesi browser yang bisa, jelaskan dan lanjutkan di browser |
| AT07 | Uji aturan PDF umum dengan akun privat dan dengan tautan browser bertanda tangan tanpa akun teridentifikasi | Nol transfer otomatis tanpa persetujuan. Aturan khusus hanya mengirim milik akun dan ke tujuan yang disetujui |
| AT08 | Pilih beberapa hasil lalu Salin ke folder, FTP, FTPS dan SFTP | Tiap protokol menghasilkan isi sesuai pembanding, sumber tetap ada dan batas resume terlihat |
| AT09 | Pindahkan ke SFTP dan S3, SFTP selesai dan S3 terputus pada 72% | Tampilkan 1 dari 2. Setelah restart hanya S3 dilanjutkan. Hapus hanya setelah semua bukti dan syarat sumber sah |
| AT10 | Hilangkan respons akhir multipart pada AWS dan endpoint kompatibel | Periksa objek akhir sebelum retry. Nol duplikasi. Jika bukti kurang, tahan sumber |
| AT11 | Nama sudah ada, crash setelah memilih nama baru | Jangan menimpa file lama. Retry memakai nama yang sama selama slot aman, jika berubah minta tindakan |
| AT12 | Server hanya membuktikan ukuran | Tampil **Terkirim · Belum terverifikasi**. Salinan lokal bertahan hingga ada bukti memadai |
| AT13 | Ganti file lokal saat retensi, lepaskan NAS saat tenggat atau uji SFTP tanpa versi | File pengganti tidak disentuh. Pada SFTP tanpa versi, baca balik ulang dengan persetujuan biaya atau simpan lokal. Pembersihan menunggu bukti dan menunjukkan sebab |
| AT14 | Transfer lengkap tetapi hapus gagal, lalu uji pembatalan retensi | Ulangi hanya penghapusan. Membatalkan retensi tidak mengubah hasil di tujuan |
| AT15 | Offline lebih dari 72 jam, aturan dan endpoint berubah | Hitung ulang jendela, minta persetujuan perubahan tujuan dan jangan menggandakan pekerjaan |
| AT16 | Disk penuh, volume terlepas atau migrasi gagal | Berhenti aman. Nol penulisan salah volume, publikasi palsu dan hapus otomatis |
| AT17 | Tutup UI, jeda manual, restart worker, buka UI dan luncurkan ulang | Pekerjaan layak pulih, jeda bertahan dan hanya ada satu worker BDSM per pengguna |
| AT18 | Putuskan akun lalu periksa log, profil dan ekspor | Tidak ada kata sandi, token, cookie atau tautan bertanda tangan. Pekerjaan terkait menunggu akun yang benar |

**Penerimaan lintas aplikasi.** Saat BDSM masih menggunakan file, minta BTFS memindahkan atau menimpanya. BTE-017 harus mempertahankan file dan menjelaskan alasan. Uji pula paket BDSM sendirian dan setelah BTFS dihapus. Antrean, konfigurasi, akun dan kemampuan transfer BDSM harus tetap sama.

## 11. Pemetaan PRD v1.0

Tabel ini mempertahankan makna ID lama. Kolom keputusan menjelaskan pemindahan tanggung jawab. Tabel AT di atas mempertahankan penomoran uji asli.

| ID atau bagian lama | Pemilik dan ID sekarang | Keputusan |
|---|---|---|
| UI01, UI02, UI03, UI04, UI05, UI06, UI07 | BDSM-002, BDSM-016 | Bingkai, header, aktivitas, daftar, detail, footer dan aksesibilitas tetap di desktop |
| DL01 | BDSM-003 | Masukan dan pratinjau per file |
| DL02, DL03 | BDSM-004, BDSM-005, BDSM-006 | Pembagian rentang, offset dan resume web tetap di BDSM |
| DL04, DL06 | BDSM-006, BDSM-014 | Kendali, antrean dan gangguan lingkungan |
| DL05 | BDSM-007, BTE-002 | BDSM memublikasikan artefak tervalidasi sebelum BTE menerimanya |
| ST01, ST02, ST03, ST06 | BDSM-008, BDSM-015 | Profil Site, akun, Dropbox dan pencabutan akses |
| ST04, ST05 dan kontrak ekstensi | BDSM-005, BDSM-008, BDSM-009 | Pembaruan tautan dan bantuan browser |
| AU01, AU02, AU03, AU04, AU05 | BDSM-013, BTE-004 | BDSM memilih dan membekukan kebijakan, BTE menjaga identitas rencana |
| AU06, AU07 | BDSM-014, BTE-011 | Kebijakan jadwal dan batas milik BDSM. BTE menjalankan bagian transfer |
| SEC01, SEC02, SEC03 | BDSM-008, BDSM-015, BTE-019 | Rahasia, OAuth, validasi transport dan host |
| SEC04, SEC05 | BDSM-009, BDSM-013, BDSM-015 | Kanal browser dan persetujuan file privat |
| SEC06, SEC07 | BDSM-007, BDSM-015, BTE-017, BTE-019 | Jalur, penanda asal, diagnostik dan pemisahan data |
| Bagian 7 dan 9 | BDSM-010, BDSM-011, BDSM-012, BTE-003 hingga BTE-018 | Interaksi tetap di aplikasi. Eksekusi, rekonsiliasi, bukti dan pembersihan terpusat di library |
| Bagian 10 dan 12 | BDSM-001, BDSM-015, BDSM-016, BTE-019 | Data tetap terpisah, target performa dipertahankan |
| B01, B02, B03, B04, B05 | Bagian 9 dan PRD BTE bagian 9 | Pemilik dipisahkan per komponen dan diuji dalam paket |
| AT01–AT07, AT08–AT14, AT15–AT18 | Bagian 10, BDSM-001 hingga BDSM-016 | Semua 18 kasus dipertahankan, termasuk sanitasi diagnostik |
| Cakupan lanjutan dan bagian 14 | BDSM-017, BDSM-018, BDSM-019 | Fitur P1 dan P2 tetap dilacak. Urutan pengembangan dan kalender diputuskan pada tahap perencanaan berikutnya |

## 12. Keputusan rilis dan referensi

Tahan rilis jika satu P0, AT01–AT18, B01–B05 atau pengujian isolasi gagal. Kebocoran rahasia, campuran revisi, pengiriman tanpa izin dan penghapusan prematur selalu menghalangi rilis. Catat pengukuran dan tinjauan produk sebelum perubahan target performa.

| Risiko atau keputusan terbuka | Usulan untuk ditinjau |
|---|---|
| Platform, browser dan Site pertama | macOS Apple Silicon, Chromium dan Dropbox. Validasi akses resmi, distribusi dan izin sebelum menyatakan dukungan |
| Resume terbatas pada URL sesi atau server lama | Pertahankan alur bantuan dan unduh ulang terpisah dengan persetujuan. Tidak menurunkan standar identitas |
| Endpoint non-AWS dan biaya baca balik | Mulai dengan MinIO. Uji tambahan R2 per paket. Tampilkan biaya lalu lintas sebelum pengguna menyetujui verifikasi |
| Target memori dan 100.000 entri | Periksa pada build rilis. Jika gagal, prioritaskan virtualisasi, penggabungan event dan pengukuran ulang |

Rujukan primer ditinjau 28 Desember 2026. Kontrak dan rujukan provider transfer berada di [PRD BTE](./PRD-BTE.md).

- [RFC 9110 tentang HTTP](https://www.rfc-editor.org/rfc/rfc9110.html#section-13.1.5), [libcurl multi](https://curl.se/libcurl/c/libcurl-multi.html) dan [OAuth untuk aplikasi native](https://www.rfc-editor.org/rfc/rfc8252.html).
- [Chrome Downloads](https://developer.chrome.com/docs/extensions/reference/api/downloads), [Native Messaging](https://developer.chrome.com/docs/extensions/develop/concepts/native-messaging), [Dropbox File Access](https://docs.dropboxapi.com/dropbox-api/docs/file-access) dan [Dropbox content hash](https://docs.dropboxapi.com/dropbox-api/docs/technical-reference/content-hash).
- [MEGA SDK](https://github.com/meganz/sdk) dan [kebijakan pengembang YouTube](https://developers.google.com/youtube/terms/developer-policies).
