# Blood Transfer Engine (BTE)

**PRD 1.0 · Draf untuk peninjauan · 28 Desember 2026**  
Library internal dalam monorepo `blood-transfer` · Konsumen pertama [BDSM](./PRD-BDSM.md) dan [BTFS](./PRD-BTFS.md)

## 1. Keputusan produk

BTE memberi kedua aplikasi cara yang sama untuk memindahkan byte, membuktikan hasil, dan memulihkan pekerjaan setelah gangguan. Pengembang cukup menyerahkan revisi sumber, daftar tujuan dan keputusan pengguna. BTE mengembalikan hasil **per tujuan** serta keputusan terpisah mengenai sumber. Aplikasi bisa menjelaskan mengapa pengiriman selesai tetapi file asal masih disimpan.

| Pengguna | Masalah yang dihadapi | Keberhasilan yang diukur |
|---|---|---|
| Pengembang BDSM | Mengirim ulang unduhan yang sudah selesai atau menghapus satu-satunya salinan | Pada gangguan tujuan kedua, nol permintaan unduh web baru dan nol kirim ulang ke tujuan pertama |
| Pengembang BTFS | Dua lokasi mendukung operasi yang berbeda | Setiap rute yang ditawarkan memiliki bukti kemampuan, estimasi biaya dan jalur pemulihan. Rute terlarang selalu memiliki alasan |
| Pengembang adapter dan konsumen berikutnya | Perubahan provider dapat mengubah makna sukses | Satu rangkaian uji kontrak untuk seluruh adapter yang diaktifkan. Konsumen tanpa UI dapat menyelesaikan satu transfer |
| QA dan tim rilis | Crash di antara efek eksternal dan pencatatan lokal | Dalam 50 interupsi per aplikasi, nol korupsi, duplikasi hasil terverifikasi dan penghapusan tanpa bukti |

**P0** wajib untuk rilis pertama pada produk yang mengaktifkannya. **P1** tahap berikutnya. **P2** pengembangan lanjutan. Prioritas dan angka baru dalam draf adalah usulan produk. Seluruh uji di dokumen ini masih direncanakan. Nomor PRD terpisah dari versi biner.

**Batas.** BTE tidak memilih akun, membuat aturan pengguna, menangkap unduhan web, menampilkan dialog, menghitung selisih Mirror, atau menjalankan layanan pusat. BTE dapat menolak tindakan berbahaya meskipun aplikasi memintanya. Tidak ada janji transaksi atomik lintas server.

## 2. Satu workspace, dua produk mandiri

Satu workspace Blood menampung aplikasi dan library. Setiap aplikasi membawa salinan BTE, adapter yang diaktifkan, dependensi native dan worker sendiri. Diagram menunjukkan arah ketergantungan pada kontrak. Worker merangkai engine dan adapter saat aplikasi berjalan.

```mermaid
flowchart TD
  D["Desktop BDSM"] --> W["Worker BDSM"]
  F["Desktop BTFS"] --> X["Worker BTFS"]
  D --> V["Komponen Blood UI bersama"]
  F --> V
  W --> M["Modul unduhan dan aturan"]
  X --> N["Modul panel dan profil"]
  W --> E["BTE dalam setiap paket"]
  X --> E
  W --> S["bdsm.sqlite"]
  X --> T["btfs.sqlite"]
  E --> C["Kontrak BTE"]
  P["Adapter provider"] --> C
  W --> P
  X --> P
```

| Area konseptual | Pemilik dan isi | Batas dependensi |
|---|---|---|
| `apps/` | Dua desktop, worker dan host per produk. Kelak CLI serta agent BTFS | Merakit paket, IPC dan lifecycle. Tidak memanggil aplikasi saudara |
| `packages/` | BTE. Inti kontrak, eksekusi, antrean, penjadwalan, integritas, pemulihan | Inti bebas UI, skema produk dan SDK konkret. Pemisahan paket fisik dapat diputuskan kemudian |
| `providers/` | Adapter filesystem, FTP(S), SFTP, S3, GCS dan perluasan | Memenuhi kontrak inti. Tidak memilih mode bisnis. Kredensial dipinjam untuk operasi yang diizinkan |
| `modules/` | Site, unduhan dan otomasi BDSM. Koneksi, profil, perbandingan dan sinkronisasi BTFS | Setiap modul punya satu pemilik produk. Tidak mengimpor host aplikasi lain |
| `shared/` | Komponen visual Blood UI, lokalisasi, pembungkus layanan OS serta adapter penyimpanan | Visual hanya untuk desktop. Komponen nonvisual dipisahkan dan disuntikkan oleh host |
| `extensions/` | Ekstensi Chromium BDSM dan definisi pesan dengan host | Tidak mengangkut isi file dan tidak mengendalikan BTE langsung |

### Matriks keputusan dan kepemilikan

| Keputusan atau keadaan | BDSM | BTFS | BTE dan adapter | Worker masing-masing |
|---|---|---|---|---|
| Menentukan sumber | URL, akun Site, revisi web, segmen hingga file final | Pilihan panel, daftar folder, revisi lokal atau remote | Memvalidasi sumber transfer | Menyimpan snapshot dan reservasi |
| Menentukan tujuan serta izin | Pilihan manual atau versi aturan | Pilihan, profil, perubahan yang disetujui | Menilai kemampuan, konflik dan biaya | Mengikat referensi akun serta versi profil |
| Menjadwalkan | Jendela, jaringan, baterai, prioritas unduh | Jadwal transfer dan kebijakan lokasi | Menghitung kelayakan, urutan, retry dan kuota sesuai kebijakan | Menyediakan waktu, kondisi OS dan eksekusi |
| Mengelola byte | Hanya unduhan web sebelum serah terima | Tidak ada mesin transfer kedua | Membaca, menulis, melanjutkan, memverifikasi dan memublikasikan | Menyediakan I/O, persistensi, rahasia sementara dan izin |
| Menghapus sumber transfer | Meminta mode untuk hasil lokal | Meminta mode untuk sumber pilihan | Memeriksa syarat akhir dan melakukan operasi terlindungi | Merekam niat, mengoordinasikan akses, menyimpan bukti |
| Mengelola file di luar transfer | File kerja dan riwayat unduhan | Daftar, rename, hapus eksplisit, perhitungan Mirror | Primitif akses terjaga, tanpa kebijakan Mirror | Mengesahkan konteks tindakan dan mencatat hasil |
| Memberi tahu pengguna | Status unduhan, pengiriman, salinan lokal | Panel, pratinjau, antrean, riwayat | Peristiwa terstruktur dan alasan | Mengirim ringkasan, menjalankan notifikasi sesuai kebijakan |

**Isolasi.** Satu worker per pasangan aplikasi dan pengguna OS. Masing-masing memiliki satu penulis logis SQLite 3 lokal, namespace kredensial, konfigurasi, direktori sementara dan antrean sendiri. Tidak ada database antrean bersama. Peluncuran kedua menghubungi worker yang sudah ada melalui IPC lokal berversi untuk pengguna yang sama. Bila versinya tidak cocok, tawarkan pemulihan paket. Jangan membuka penulis kedua.

Tutup jendela mempertahankan worker saat mode latar aktif. Bila nonaktif, tawarkan keluar tertib. **Keluar sepenuhnya** menghentikan penerimaan pekerjaan, mengamankan progres, mencatat finalisasi yang belum pasti, lalu berhenti. Saat login OS, mulai hanya jika diizinkan. Saat komputer mati tidak ada transfer lokal. Saat restart, jalankan migrasi dan rekonsiliasi sebelum menjadwalkan ulang. Jeda manual bertahan. Penghapusan instalasi satu produk hanya menawarkan penghapusan data miliknya dan tidak menghapus hasil transfer, data produk lain atau reservasi milik pihak lain.

## 3. Kontrak normatif

ID berikut menjadi rujukan kedua PRD aplikasi. Kebutuhan mencakup aturan terperinci di bagian sesudah tabel. Kolom terakhir adalah kriteria penerimaan minimum untuk tiap ID. Satu **rencana** mengikat satu revisi file. Pilihan folder atau banyak file menghasilkan satu kelompok rencana dengan ringkasan terpisah.

| ID | Prioritas | Kontrak dan data minimum | Bukti penerimaan |
|---|---|---|---|
| BTE-001 | P0 | Host dan distribusi mandiri, konfigurasi adapter dan versi yang dibundel | Bangun konsumen tanpa UI. Pasang, perbarui, lalu lepas tiap aplikasi bergantian tanpa mengganggu pekerjaan lainnya |
| BTE-002 | P0 | Sumber memuat identitas lokasi, akun referensi, path atau key, jenis, ukuran opsional, revisi dan bukti isi | Path alias ke file yang sama ditolak sebagai tujuan. Revisi pengganti dengan ukuran sama menghentikan resume |
| BTE-003 | P0 | Tujuan mengikat profil dan versinya, identitas akun, akar, nama akhir, prasyarat tulis serta kemampuan bertanggal | Perubahan akun, endpoint atau volume membatalkan hasil pemeriksaan lama dan menahan pengiriman sampai disetujui ulang |
| BTE-004 | P0 | Rencana tetap berisi ID permintaan, grup, sumber, tujuan unik, mode, retensi, izin, jadwal dan metode | Replay permintaan identik menghasilkan ID lama. Muatan berbeda dengan ID sama ditolak. Perubahan aturan tidak mengalihkan rencana |
| BTE-005 | P0 | Satu pekerjaan per tujuan. ID tetap, status, percobaan, waktu berikut, versi keadaan, pemilik eksekusi dan hasil masing-masing | SFTP berhasil dan S3 putus pada 72% menghasilkan 1 dari 2. Pemulihan mengeksekusi S3 saja |
| BTE-006 | P0 | Pemeriksaan kemampuan dan pratinjau rute mengembalikan arah, byte, ruang sementara, syarat online, batas, konflik dan alasan penolakan | Tanpa izin baca sumber atau ruang cukup untuk staging, tidak ada pengiriman. Nilai tak diketahui tidak ditampilkan sebagai nol |
| BTE-007 | P0 | Perintah menyertakan ID, lingkup, versi keadaan yang diharapkan dan otorisasi. Dukung mulai, jeda, lanjut, batal, retry, ubah prioritas, verifikasi dan batalkan retensi | Perintah ganda berdampak sekali. Perintah basi mengembalikan keadaan terkini. Lanjut sesudah batal ditolak |
| BTE-008 | P0 | Peristiwa bernomor per pekerjaan, progres byte unik, total opsional, laju, tahap, waktu, percobaan dan kaitan rencana | UI yang terputus pulih lewat snapshot dan urutan berikut. Duplikat tidak menambah progres. Total tak diketahui tidak menghasilkan persentase palsu |
| BTE-009 | P0 | Kegagalan menyatakan tahap, sebab aman, kepastian efek, kelayakan retry, waktu dan tindakan pemulihan | Bedakan izin ditolak, gangguan jaringan, integritas gagal dan hasil tak pasti. Semua punya tindakan tanpa membuka rahasia |
| BTE-010 | P0 | Checkpoint berisi revisi, rentang atau bagian persisten, tujuan sementara, sesi terlindungi, niat publikasi dan bukti yang telah diakui | Matikan proses sebelum dan sesudah flush. Tidak satu pun byte yang belum tersimpan diklaim selesai |
| BTE-011 | P0 | Antrean persisten, prioritas, batas paralel, pembatas laju dan jadwal per host | Setelah 72 jam offline, hanya pekerjaan sah yang berjalan dalam jendela berikutnya. Jeda tetap berlaku dan batas tidak terlampaui |
| BTE-012 | P0 | Konflik nama dan publikasi melindungi tujuan yang sudah ada. Bekukan nama sebelum efek eksternal | Crash setelah pemilihan nama tidak menghasilkan akhiran baru. Jika slot direbut, hentikan tanpa menimpa |
| BTE-013 | P0 | Rekonsiliasi membedakan hasil terbukti, belum terjadi, konflik dan belum pasti | Hilangkan balasan akhir multipart pada AWS dan endpoint kompatibel. Tidak ada objek atau versi tambahan akibat retry buta |
| BTE-014 | P0 | Bukti verifikasi memuat metode, algoritme, cakupan, nilai pembanding, versi tujuan, waktu dan hasil | Ukuran saja atau ETag multipart saja tidak menghasilkan sukses terverifikasi. Satu byte berbeda menggagalkan verifikasi |
| BTE-015 | P0 | Pembatalan menghentikan kerja baru, mengamankan fase berjalan dan membatasi pembersihan ke bagian milik pekerjaan | Batal saat publikasi memicu pemeriksaan hasil. Objek yang sudah terbit tidak ikut dihapus. Pekerjaan batal tidak mengizinkan hapus sumber |
| BTE-016 | P0 | Salin, Pindahkan dan Salin dengan retensi menghasilkan keputusan sumber terpisah dan dapat diaudit | Satu tujuan gagal, dilewati atau tak terbukti menahan sumber. Ulangi hapus tidak mengirim ulang. Pembatalan retensi mempertahankan file |
| BTE-017 | P0 | Koordinasi pembaca, penulis dan reservasi lintas worker untuk operasi yang menyentuh file yang sama | BTFS tidak bisa menimpa, mengganti nama atau menghapus file yang masih dibutuhkan BDSM, termasuk sesudah restart |
| BTE-018 | P0 | Adapter dasar, transfer langsung lokal dan staging lokal untuk dua remote | Buktikan baca, tulis, daftar, gangguan dan hasil cocok pada setiap profil yang diaktifkan. Putus unggah tidak mengulang tahap pertama yang masih sah |
| BTE-019 | P0 | Penyimpanan oleh host, pemulihan versi, keamanan, privasi, batas sumber daya dan bukti rilis | Migrasi gagal menghentikan mutasi. Log bersih, buffer terbatas dan seluruh gerbang terkait pada bagian 9 lulus |
| BTE-020 | P0 | Adapter GCS untuk BTFS dengan generasi, unggah resumable dan verifikasi | Permintaan yang memakai generasi basi ditahan. Setelah restart lanjut dari offset server yang sah. BDSM dapat dikemas tanpa adapter ini |
| BTE-021 | P1 | Salin di sisi server dalam ruang provider yang kompatibel | Sumber dan tujuan dipatok ke prasyarat yang tepat. Ukur tanpa aliran isi melalui laptop dan periksa hasil akhir |
| BTE-022 | P1 | Streaming antar-remote melalui buffer terbatas | Tujuan yang lambat membatasi pembacaan. Setelah putus, lanjut hanya dari titik yang bisa dibuktikan pada kedua sisi |
| BTE-023 | P1 | Adapter WebDAV, SMB langsung, Drive, OneDrive, Dropbox, B2 dan Azure Blob | Masing-masing lulus matriks kapabilitasnya sendiri sebelum diaktifkan oleh produk |
| BTE-024 | P2 | Konsumen agent BTFS dan adapter tambahan SharePoint, MEGA, Swift, Box | Uji konsumen tanpa UI, kepemilikan eksekusi tunggal dan independensi tiap adapter |

## 4. Siklus pekerjaan dan kendali

Worker menerima permintaan sah, memeriksa kemampuan tanpa menulis data pengguna, menangani konflik lalu menyimpan rencana dan pekerjaan sebelum mengakui penerimaan. Setiap tujuan berjalan independen. Perubahan penting disimpan bersama peristiwanya sebelum diberitahukan ke UI. Jika satu efek eksternal mungkin sudah terjadi, pemeriksaan hasil mendahului tindakan selanjutnya.

```mermaid
stateDiagram-v2
  [*] --> Antre
  Antre --> Aktif : syarat terpenuhi
  Antre --> Menunggu : belum layak
  Menunggu --> Antre : syarat pulih
  Aktif --> Menunggu : gangguan yang aman diulang
  Aktif --> Finalisasi : byte lengkap dan niat tercatat
  Finalisasi --> Verifikasi : hasil akhir tersedia
  Finalisasi --> Rekonsiliasi : respons hilang
  Rekonsiliasi --> Verifikasi : hasil ditemukan
  Rekonsiliasi --> Antre : belum terjadi dan masih diminta
  Rekonsiliasi --> Dibatalkan : belum terjadi dan sudah dibatalkan
  Rekonsiliasi --> Tertahan : bukti tidak cukup
  Verifikasi --> Berhasil : isi dan revisi cocok
  Verifikasi --> Tertahan : perlu bukti atau izin
  Verifikasi --> Gagal : isi berbeda
  Aktif --> Gagal : batas percobaan tercapai
  Aktif --> Dijeda : checkpoint aman
  Antre --> Dijeda : jeda manual
  Dijeda --> Antre : lanjut disetujui
  Tertahan --> Rekonsiliasi : bukti baru
  Gagal --> Antre : retry aman
  Antre --> Dibatalkan : batal
  Aktif --> Dibatalkan : berhenti tanpa publikasi
  Antre --> Dilewati : konflik dan pilihan lewati
  Berhasil --> [*]
  Dibatalkan --> [*]
  Dilewati --> [*]
```

Diagram memperlihatkan jalur utama per tujuan. Tabel berikut melengkapi jalur interupsi. Pekerjaan yang berjalan kembali memakai ID lama, nomor percobaan baru dan checkpoint terakhir yang sah.

| Tindakan | Diperbolehkan bila | Hasil atau larangan |
|---|---|---|
| Mulai atau lanjut | Antre layak atau pengguna melepas jeda | Periksa ulang izin, revisi, ruang, kemampuan serta kunci. Antrean menunggu tidak melewati jadwal |
| Jeda | Antre, menunggu atau aktif | Hentikan pada batas aman. Saat finalisasi, verifikasi atau rekonsiliasi, simpan permintaan dan selesaikan penentuan hasil dahulu |
| Batalkan tujuan atau grup | Belum terminal | Hentikan bagian baru. Bila ada efek yang meragukan, rekonsiliasi dahulu. Jika terbit, catat hasil nyata dan veto pembersihan sumber. Sisanya dibatalkan. Keberhasilan terdahulu tetap ada |
| Coba lagi | Gagal dengan sebab teratasi atau tunggu retry yang aman | Periksa ulang tujuan yang dipilih saja. Status tertahan membutuhkan bukti atau keputusan baru. Hasil belum pasti tidak dapat dipaksa menjadi gagal |
| Ubah prioritas atau batas | Pekerjaan belum terminal | Terapkan pada giliran berikut. Jangan mengganti isi rencana, memotong permintaan final, atau menghidupkan jeda |
| Verifikasi lagi | Hasil tersedia, tetapi bukti kurang | Minta izin biaya baca balik. Perubahan versi menahan pekerjaan. Jangan mengirim ulang hanya untuk memperbarui bukti |
| Batalkan retensi atau ulangi hapus | Sebelum penghapusan dimulai atau setelah kegagalan pembersihan | Serialkan kedua perintah. Jika penghapusan telah dimulai, laporkan hasil nyata. Tidak ada janji pemulihan file terhapus |

**Pembatalan saat respons belum pasti.** Catat pembatalan dan larangan menghapus sumber secara persisten sebelum mengakuinya. Setelah restart, hasil yang sudah terbit tetap diverifikasi dan ditampilkan dengan larangan tersebut. Jika terbukti belum terbit, batalkan tanpa memasukkan ulang ke antrean. Aturan ini mengungguli seluruh jalur retry dan pembuatan sesi pengganti.

**Progres.** Bedakan byte sumber logis, byte jaringan masuk dan keluar, byte unik per tujuan serta byte verifikasi. Hitung kemajuan dari rentang tidak tumpang tindih atau bagian yang diakui. Kecepatan dan ETA hanya saat sampel cukup. Jangan menjumlahkan fase staging sebagai dua kali ukuran file. Rencana menampilkan jumlah tujuan berhasil dari total beku dan alasan untuk sisanya. Peristiwa kemajuan boleh digabung. Perubahan status, alasan, keputusan sumber dan hasil akhir harus dapat dipulihkan melalui snapshot.

**Kegagalan.** Gangguan sementara tanpa efek tak pasti memakai maksimum lima percobaan ulang otomatis dengan jeda bertambah dan variasi acak. Hormati penundaan server dan turunkan paralelisme saat dibatasi. Login, izin, host key berubah, jadwal, volume, ruang, jaringan offline dan jeda menunggu pemulihan tanpa menghabiskan kuota. Revisi berubah memerlukan rencana baru. Kegagalan integritas mengisolasi hasil dan memerlukan investigasi. Setelah batas retry, pengguna dapat meminta percobaan baru yang tetap melewati rekonsiliasi.

**Kebijakan antrean.** Terapkan batas terkecil dari aplikasi, tujuan, host dan pekerjaan. Kuota masuk dan keluar terpisah per aplikasi, termasuk tahap staging serta baca balik. Utamakan prioritas tinggi, FIFO pada tingkat sama dan beri giliran pada antrean lama agar tetap maju. Penjadwalan menyimpan zona waktu pilihan, jendela dan waktu absolut UTC. Jendela melewati tengah malam diperbolehkan. Satu kejadian kalender dieksekusi paling sekali, termasuk perubahan jam lokal. Saat jendela tutup, jeda pada checkpoint yang aman. Lewat beberapa jendela tidak menimbulkan ledakan pekerjaan saat perangkat menyala.

## 5. Kemampuan provider dan jalur data

Ini adalah **target validasi**, bukan daftar sertifikasi. **U** berarti fungsi dasar yang harus diuji, **K** bersyarat pada endpoint, build, izin atau operasi, **—** tidak ditawarkan melalui jalur itu. **R/W** pada resume memisahkan baca dan tulis. Checksum berarti bukti yang dapat dibandingkan, termasuk melalui baca balik bila diizinkan. Versi berarti identitas revisi yang dapat dipakai kembali. Rename berarti perubahan nama langsung. Copy server berarti isi tidak melewati host lokal. Kemampuan yang tersedia di server tetap tunduk pada prioritas metode.

| Provider | Baca | Tulis | Daftar | Resume R/W | Multipart unggah | Checksum | Versi | Rename | Copy server |
|---|---|---|---|---|---|---|---|---|---|
| Folder lokal dan disk eksternal | U | U | U | U/U | — | U | K | K | — |
| Volume terpasang termasuk NAS | U | U | U | K/K | — | K | K | K | — |
| FTP | U | U | U | K/K | — | K | — | K | — |
| FTPS | U | U | U | K/K | — | K | — | K | — |
| SFTP | U | U | U | K/K | — | K | — | K | K |
| Amazon S3, bucket umum | U | U | U | K/U | U | K | K | — | K |
| S3-compatible, MinIO dan R2 diuji terpisah | U | U | U | K/K | U | K | K | — | K |
| GCS, jalur JSON API | U | U | U | K/U | — | U | U | — | K |
| WebDAV | K | K | K | K/K | — | K | K | K | K |
| SMB langsung | K | K | K | K/K | — | K | K | K | K |
| Drive, OneDrive, Dropbox dan cloud drive lain | K | K | K | K/K | K | K | K | K | K |

Unsur **U** diuji dengan akun yang memiliki hak yang sesuai. Profil terbatas tetap bisa digunakan hanya untuk operasi yang diizinkan. Uji koneksi memisahkan daftar, baca, tulis, verifikasi, resume dan pembersihan. Uji tulis hanya atas persetujuan dengan nama unik, menampilkan sisa objek bila pembersihan gagal. Simpan waktu uji dan identitas lingkungan. Kemampuan yang belum diketahui menonaktifkan operasi yang bergantung padanya.

| Arah dan batas produk | BDSM | BTFS | Jalur yang diizinkan |
|---|---|---|---|
| Lokal → lokal atau volume, lokal → FTP, FTPS, SFTP, S3 dan kompatibel | P0 untuk hasil final | P0 | Stream file langsung ke tujuan dengan buffer terbatas, tanpa salinan penuh tambahan selain file tujuan sementara |
| Remote → lokal atau volume | BTE hanya untuk verifikasi tujuan. Unduhan web milik BDSM | P0 | Baca ke file kerja lalu publikasikan lokal |
| Remote → remote, termasuk provider berbeda | Di luar alur | P0 | Staging lokal per file selesai dan tervalidasi sebelum unggah |
| GCS | P1 sebagai tujuan | P0 untuk kedua arah dan staging | BTE-020. Rekam generasi, offset dan checksum yang sesuai |
| WebDAV, SMB langsung, Dropbox, Drive dan OneDrive | P1 sebagai tujuan | P1 | BTE-023. Akun Site BDSM tidak otomatis menjadi profil tulis |
| B2 dan Azure Blob | B2 di luar sasaran, Azure P2 | P1 | BTE-023. Kesiapan adapter terpisah dari aktivasi aplikasi |
| MEGA, SharePoint, Swift, Box | MEGA tujuan P2, lainnya di luar sasaran | P2 | BTE-024. Evaluasi SDK, kebijakan dan lisensi setiap layanan |

**Batas protokol.** Untuk folder, cocokkan volume, identitas file dan direktori induk sebelum setiap mutasi. Volume yang dilepas tidak boleh menghasilkan folder pengganti. Uji kemampuan pada NAS terpasang secara terpisah dari SMB langsung. Pada FTP dan FTPS, gunakan mode biner dan uji restart baca serta tulis terpisah. FTPS wajib melindungi kanal kontrol dan data. FTP biasa memerlukan peringatan dan persetujuan eksplisit per profil. Pada SFTP, validasi host key dan cocokkan isi prefiks sebelum melanjutkan. Tanpa identitas revisi yang dapat dibuktikan, mulai salinan baru secara terpisah setelah persetujuan atau tahan pekerjaan.

Untuk S3, bedakan region, endpoint, gaya alamat, dukungan kondisi final, versioning dan checksum. Jangan mewariskan kemampuan AWS ke MinIO atau R2. Uji ukuran bagian yang diizinkan, daftar bagian berhalaman dan kombinasi algoritme per endpoint. Untuk GCS, prioritaskan unggah resumable JSON dan prasyarat generasi, termasuk larangan membuat objek jika nama sudah terisi. Lindungi URI sesi seperti kredensial. Bedakan generasi isi dari perubahan metadata. Jangan menganggap folder virtual sama dengan direktori nyata.

### Pemilihan metode

| Metode | Jalur dan biaya untuk file S byte | Pemulihan dan kehadiran |
|---|---|---|
| Langsung P0, satu sisi lokal | Lokal ↔ remote, sekitar S byte satu arah. Lokal ↔ lokal tidak memerlukan internet. Tujuan lokal baru perlu ruang S | Worker lokal aktif. Lanjut dari rentang atau bagian terbukti. Bila mustahil minta persetujuan mulai lagi |
| Staging P0, kedua sisi remote | Sumber → disk privat → tujuan. Sekitar S masuk dan S keluar, tambahan S ruang staging per file aktif beserta margin | Laptop dan worker aktif. Tahap baca dan tulis dipulihkan terpisah. Gunakan kembali staging yang cocok dan tervalidasi |
| Copy server P1 | Provider → provider dalam kombinasi yang mendapat izin. Hanya kontrol dan bukti lewat host kecuali baca balik | Host mengirim dan memeriksa hasil. Hanya operasi yang diakui asinkron oleh provider dapat berjalan sendiri. Cek status sebelum mengulang |
| Streaming antar-remote P1 | Sumber → RAM terbatas → tujuan. Sekitar 2S melewati host, tanpa staging penuh | Kedua koneksi dan worker harus aktif. Jika offset bersama tak bisa dibuktikan, tahan dan tawarkan staging atau mulai baru |
| Agent BTFS P2 | Sumber → agent → tujuan atau copy server dari agent. Disk dan lalu lintas bergantung metode agent | Laptop boleh mati setelah penerimaan persisten oleh agent dan seluruh dependensi tersedia di sana. Agent harus tetap hidup |

Angka mengecualikan overhead, retry dan verifikasi. Baca balik penuh menambah S byte masuk bila tujuannya remote. Untuk banyak tujuan, jumlahkan byte keluar per tujuan. Staging yang sama dapat dibaca bersama bila revisi dan hak identik. Cadangkan ruang sesuai jumlah berkas yang benar-benar aktif. Jangan beralih dari copy server ke jalur yang memakai disk atau lalu lintas lokal tanpa persetujuan baru. Copy server kelak memerlukan pengujian tersendiri untuk CopyObject atau UploadPartCopy, GCS rewrite maupun ekstensi SFTP yang benar-benar didukung.

## 6. Pemulihan, verifikasi dan perlindungan sumber

### Dari niat hingga hasil akhir

1. **Ikat identitas.** Simpan referensi akun, revisi profil, volume atau namespace, identitas file atau key, revisi, ukuran dan bukti isi. Normalisasi sesuai aturan tujuan termasuk kapitalisasi dan Unicode. Tolak jalur keluar dari akar, alias sumber, tautan berputar dan tujuan di dalam pohon sumber yang akan disalin rekursif.
2. **Pilih nama.** Default simpan dengan nama baru seperti `laporan (1).pdf`. Alternatifnya tanya, lewati, bandingkan isi, atau timpa setelah persetujuan khusus. Bekukan nama dan prasyarat sebelum menulis. Jika slot berubah, hentikan. Tanpa jaminan anti-timpa, batasi ke ruang tujuan eksklusif yang dapat dibuktikan atau nonaktifkan publikasi tersebut.
3. **Tulis dan catat.** Gunakan nama sementara unik atau sesi unggah yang terikat pekerjaan. Setelah flush lokal atau pengakuan server, simpan rentang setengah terbuka 64-bit, sesi, nomor bagian, ukuran dan bukti bagian. Target checkpoint tiap 2 detik atau 16 MiB perubahan per pekerjaan, yang lebih dahulu. Bagian belum diakui tetap tentatif meski melewati interval.
4. **Publikasikan.** Periksa isi sementara bila tersedia. Catat niat, identitas operasi, versi yang diharapkan dan prasyarat nama sebelum rename atau finalisasi. Pastikan hasil API lengkap, termasuk isi respons. Untuk objek, publikasi bisa mendahului verifikasi akhir. Jangan menyatakan sukses lebih dahulu.
5. **Buktikan hasil.** Ikat bukti ke nama dan versi akhir. Terima checksum penuh yang setara, seluruh bagian yang terbukti beserta susunan dan hasil akhirnya, atau baca balik penuh yang cocok. Jangan menyamakan checksum komposit dengan checksum penuh. Jika bukti hanya jumlah byte, tampilkan **Terkirim · Belum terverifikasi** dan tahan penghapusan. Jika isi berbeda, laporkan kegagalan dan jangan menimpa otomatis.
6. **Pisahkan pembersihan.** Simpan hasil setiap tujuan sebelum menghitung keputusan sumber. File kerja milik engine dapat dibersihkan setelah tidak dibutuhkan untuk pemulihan. Staging bukan sumber asli dan bukan bukti bahwa tujuan telah terverifikasi.

### Kehilangan respons akhir atau crash

| Keadaan hasil pemeriksaan | Keputusan yang dapat diuji |
|---|---|
| Objek akhir cocok dengan operasi, revisi, ukuran dan bukti isi | Adopsi hasil sekali dan lanjutkan evaluasi tanpa membuat sesi atau versi baru |
| Sesi masih aktif, belum ada publikasi dan tidak ada finalisasi yang masih berjalan | Cocokkan seluruh halaman bagian dengan jurnal lokal. Unggah hanya bagian yang kurang. Untuk GCS, ikuti offset persisten dari server |
| Sesi hilang dan hasil akhir terbukti tidak ada, operasi lama pasti berhenti | Mulai sesi pengganti dengan identitas pekerjaan dan nama tetap, setelah memeriksa ulang sumber serta prasyarat tujuan |
| Nama ditempati versi lain atau kondisi penulisan ditolak | Tandai konflik. Jangan menganggap objek milik pekerjaan hanya karena namanya sama |
| Pemeriksaan ditolak, hasil ambigu, daftar belum lengkap atau respons sukses berisi kesalahan | Tahan finalisasi dan pembersihan sampai hasil dapat direkonsiliasi. Minta akses atau pemeriksaan pengguna, tanpa retry yang bisa menggandakan hasil |

Pada S3, simpan ID unggah terlindungi, urutan bagian, ETag dan checksum masing-masing. Daftar server berfungsi sebagai pembanding jurnal. Setelah kehilangan respons CompleteMultipartUpload, periksa objek akhir dan versi lebih dahulu. Status HTTP 200 saja tidak cukup. Jika operasi tidak dapat dikaitkan dengan hasil secara meyakinkan, tahan meskipun ukuran sama. Prinsip ini juga berlaku saat koneksi terputus setelah rename atau penghapusan.

**Endpoint tanpa versi bawaan.** Pada FTP atau SFTP, identitas salinan lokal yang dibekukan dan perbandingan isi penuh melalui baca balik yang konsisten dapat membuktikan hasil satu sesi. Untuk sumber remote tanpa revisi, ulangi pembacaan lengkap dan cocokkan dengan snapshot sebelum memakainya jika tidak ada bukti resmi lain. Ukuran, tanggal dan prefiks saja tidak membuktikan keseluruhan revisi. Tanpa bukti kuat yang masih sah, jangan menyambung parsial atau menghapus otomatis. Saat retensi jatuh tempo, verifikasi ulang isi tujuan tanpa versi melalui baca balik di bawah kondisi stabil atau tahan penghapusan.

### Keputusan sumber untuk satu atau banyak tujuan

Semua tujuan yang disetujui pada P0 adalah **wajib**. Daftar tidak boleh menyusut akibat pembatalan, lewati, kegagalan atau perubahan profil. Kebijakan berlaku per revisi file, termasuk ketika satu file digunakan beberapa rencana.

| Mode | Keputusan normal | Kondisi penahan |
|---|---|---|
| Salin, default | Simpan sumber. Tidak ada pekerjaan hapus | Intent Salin yang masih berlaku menghalangi pembersihan otomatis rencana lain sampai pengguna melepaskannya secara eksplisit |
| Pindahkan | Setelah seluruh tujuan terverifikasi, buat satu niat pembersihan untuk revisi tersebut | Satu hasil belum pasti, pembaca lain, penggantian file atau tidak ada operasi aman menahan penghapusan |
| Salin dengan retensi | Tenggat dihitung dari waktu tujuan wajib terakhir terverifikasi. Pilih 1 jam, 24 jam, 7 hari atau durasi khusus | Gunakan tenggat paling akhir dari semua komitmen. Membatalkan penghapusan mempertahankan sumber dan hasil tujuan |

Saat akan menghapus, ambil hak eksklusif, periksa ulang bukti seluruh tujuan masih sah, sumber masih revisi yang sama, tenggat terpenuhi, tidak ada pemakaian lain dan izin belum dicabut. Jika tujuan hilang atau tidak dapat dibaca, pertahankan sumber. Simpan niat sebelum tindakan, lalu hasilnya. Bila hapus gagal, **Ulangi penghapusan** hanya mengulang pemeriksaan dan penghapusan. Bila file tidak ditemukan setelah crash, periksa jurnal dan laporkan keadaan sebenarnya. Jangan menyentuh pengganti pada path lama.

**Koordinasi dua worker.** Pada host dan pengguna OS yang sama, kedua paket harus memahami format reservasi lokal berversi yang sama. Usulannya berupa penanda persisten minimal per identitas volume dan file serta slot nama, dilindungi kunci OS. Penanda hanya memuat identitas buram, pemilik, jenis akses dan generasi. Tidak ada antrean, rahasia atau koneksi ke database aplikasi lain. Pembaca dapat berbagi. Mutasi, rename induk dan penghapusan memerlukan eksklusivitas atas objek dan slot nama yang terpengaruh.

- Reservasi dibuat sebelum menerima pekerjaan yang memerlukan sumber. Lindungi juga file parsial, jeda, retensi dan tahapan di antara publikasi unduhan BDSM dan evaluasi otomasi. Bila pendaftaran gagal, jangan luncurkan mutasi.
- Kunci proses yang terlepas saat crash tidak membatalkan kebutuhan persisten. Rekonsiliasi saat restart, termasuk versi paket berbeda. Jangan melepaskan penanda aplikasi lain karena timeout. Saat pelepasan instalasi terkelola, selesaikan atau batalkan pekerjaan milik sendiri sebelum melepaskan penandanya.
- Jika kepemilikan tidak bisa dipastikan, tahan tindakan destruktif pada file itu saja. Tawarkan tunggu, pilih lokasi lain atau salin revisi stabil. Untuk penanda yatim, minta pemulihan kepemilikan yang dapat diverifikasi. Pekerjaan lain tetap berjalan.
- Kunci lokal tidak menjamin keadaan pada mesin lain, NAS, akun lain atau aplikasi eksternal. Diperlukan kontrol eksklusif dan prasyarat revisi yang memadai untuk mutasi. Jika salah satu syarat tidak terpenuhi, P0 hanya menawarkan **Salin** untuk sumber tersebut. Penghapusan otomatis remote lintas klien tanpa koordinasi berada di luar P0.
- Uji dua permintaan pembersihan bersamaan dari kedua worker, termasuk setelah pemulihan cadangan. Harus ada paling banyak satu penghapusan atas revisi yang diizinkan dan nol perubahan pada file pengganti.

## 7. Data lokal dan privasi

| Catatan milik worker | Invarian penyimpanan |
|---|---|
| Rencana, permintaan, tujuan, revisi dan izin | ID permintaan unik dalam aplikasi. Tujuan unik per rencana, profil berversi dan path akhir. Perubahan memerlukan persetujuan baru |
| Pekerjaan, checkpoint, bagian, niat dan hasil | Satu pemilik aktif per pekerjaan. Versi keadaan mencegah hasil worker lama menimpa hasil pemilik baru |
| Verifikasi, reservasi, tenggat dan pembersihan | Simpan bukti selama masih dipakai. Menghapus tampilan riwayat tidak menghilangkan kewajiban keselamatan |
| Peristiwa dan diagnostik | Nomor urut, waktu UTC, kode, tahap dan ID korelasi. Tanpa isi file, token, URI sesi, cookie atau URL bertanda tangan |

SQLite 3 berada pada disk lokal, dengan WAL, foreign keys aktif, transaksi singkat dan `synchronous=FULL` untuk penulis persisten. Batasi pertumbuhan WAL melalui checkpoint database yang terpisah dari checkpoint transfer. File dan staging berada di filesystem privat. Worker membuat cadangan konsisten sebelum migrasi. Gagal migrasi berarti berhenti sebelum mutasi. Sesudah pemulihan, periksa keadaan nyata sebelum menghidupkan kembali pekerjaan.

Rahasia memakai layanan OS per aplikasi, termasuk Keychain pada macOS. Bila tidak tersedia, gunakan akses sementara atau minta autentikasi lagi. Minta izin minimum, validasi rantai dan nama host TLS, blokir perubahan host key dan jangan meneruskan kredensial ke origin berbeda. Telemetri eksternal mati secara default. Ekspor diagnostik melalui pratinjau tersamarkan. Pembersihan parsial memerlukan bukti kepemilikan dan melaporkan sisa. Tidak ada penghapusan objek pengguna karena uninstall atau pengosongan riwayat.

## 8. Kelayakan teknologi dan risiko

| Bidang | Temuan dokumentasi primer dan pilihan produk | Bukti yang masih dibutuhkan |
|---|---|---|
| Blood Lang dari Anomaly | [Panduan package](https://github.com/anomalyco/blood/blob/dev/docs/guide/packages.md) mendokumentasikan `workspace.blood`, anggota dengan `package.blood`, penguncian paket dan toolchain. [Repositori](https://github.com/anomalyco/blood) mencantumkan macOS 15+ Apple Silicon untuk pengembangan | Usulan acuan pertama macOS 15+ Apple Silicon. Uji dua paket terpisah dengan toolchain yang sama. Belum menetapkan OS minimum pengguna akhir |
| Blood UI | [Panduan UI](https://github.com/anomalyco/blood/blob/dev/docs/guide/ui.md) menjelaskan `pkg/ui`, jendela, daftar dan interaksi. [Windows](https://github.com/anomalyco/blood/blob/dev/docs/windows-bootstrap.md) masih eksperimental pada x86-64 | Uji aksesibilitas, virtualisasi, tema dan lifecycle. Linux dan Windows P1 per aplikasi setelah kualifikasi |
| FFI dan TLS | [Panduan FFI](https://github.com/anomalyco/blood/blob/dev/docs/guide/ffi.md) menjelaskan C ABI, simbol, callback dan linking. [Blood](https://blood-lang.org/) masih early pre-alpha dan memperingatkan kriptografi serta TLS bawaan belum diaudit | Jangan gunakan TLS atau kriptografi bawaan Blood untuk produksi. Evaluasi [OpenSSL](https://docs.openssl.org/3.5/man3/SSL_set1_host/) terpelihara atau backend tepercaya yang kompatibel. Uji pembatalan, masa hidup memori, validasi host, lisensi dan pengemasan |
| Jaringan | [libcurl](https://curl.se/libcurl/) dengan [multi interface](https://curl.se/libcurl/c/libcurl-multi.html) untuk FTP(S) dan kandidat HTTP di BDSM. [libssh2](https://libssh2.org/) kandidat backend SSH | Periksa dukungan nyata build, SFTP, FTPS, host key, offset 64-bit dan penghentian callback. Gunakan pembungkus C tipis bila perlu |
| Object storage | [AWS CRT](https://docs.aws.amazon.com/sdkref/latest/guide/common-runtime.html) dan [aws-c-s3](https://github.com/awslabs/aws-c-s3) kandidat untuk S3. GCS memakai API resmi dan autentikasi terpelihara | Uji endpoint khusus, penandatanganan, rotasi akses, kontrol retry SDK dan perbedaan algoritme checksum |
| Persistensi | [SQLite C API](https://www.sqlite.org/cintro.html), [WAL](https://sqlite.org/wal.html), [synchronous](https://sqlite.org/pragma.html#pragma_synchronous) dan [Keychain](https://developer.apple.com/documentation/security/keychain-services) | Uji crash, disk penuh, cadangan, migrasi dan isolasi akses rahasia pada mesin bersih |

## 9. Kriteria rilis dan keputusan terbuka

Nomor B01–B05 dipertahankan dari acuan BDSM. Hanya pemilik yang bersangkutan menyatakan lulus berdasarkan bukti. Semua pengujian menggunakan data sintetis, checksum independen, akun uji dan rekaman versi aplikasi, BTE, toolchain, OS, provider, jumlah objek, byte ulang dan hasil pemulihan.

| Uji | Penanggung jawab | Syarat kelulusan |
|---|---|---|
| B01 | Desktop masing-masing | 100.000 entri dapat digulir saat ada progres, akses keyboard berfungsi dan penutupan UI tidak menghentikan worker dalam mode latar |
| B02 | Worker masing-masing, menggunakan kontrak BTE-010 dan BTE-019 | Transaksi, WAL, migrasi dan pemulihan setelah proses dihentikan paksa menghasilkan keadaan konsisten |
| B03 | BDSM untuk HTTP, BTE untuk adapter transfer | Paralelisme, pembatalan, file lebih dari 4 GB, FTPS dan SFTP tanpa callback menggantung. BTFS menguji integrasi bagian transfer |
| B04 | BTE bersama QA setiap produk | Multipart lintas restart, konflik, endpoint khusus, checksum dan respons akhir hilang di AWS S3 serta minimal satu non-AWS. Usulan MinIO untuk keduanya dan R2 tambahan wajib di BTFS |
| B05 | Distribusi masing-masing | Mesin bersih dapat memasang satu aplikasi saja, menjalankan latar dan mengakses rahasia sendiri. Host Chromium khusus BDSM. Uji pembaruan, versi berbeda dan uninstall dua arah |

**Beban uji BTE-019.** Pada Mac acuan 16 GB dan SSD lokal, jalankan file 100 GB dengan batas awal buffer isi 16 MiB per pekerjaan aktif, termasuk antrean antar-tahap. Ukur juga memori native dan RSS total sesuai PRD aplikasi. Untuk aliran aktif kontinu, rata-rata 60 detik tidak melebihi batas laju lebih dari 5%. Uji antrean campuran 100 pekerjaan tanpa kelaparan ketika slot tersedia. Jalankan 50 interupsi per aplikasi meliputi sebelum dan sesudah checkpoint, publikasi, verifikasi dan penghapusan. Semua hasil terverifikasi harus cocok. Ketidakpastian harus tampak di UI.

**Kompatibilitas dan rilis.** Beri versi SemVer terpisah pada BTE, BDSM dan BTFS. Setiap artefak dan layar diagnostik mencatat versi tepat BTE, revisi adapter, versi kontrak IPC, format reservasi, skema lokal dan versi native. Belum ada versi biner yang dikemas. Perubahan tambahan harus dapat diabaikan dengan aman, perubahan makna atau penghilangan kontrak memerlukan versi mayor dan jalur migrasi. Jika format koordinasi tidak cocok, tahan mutasi terkait tanpa memaksa pembaruan aplikasi lain.

Untuk setiap perubahan BTE, uji kedua konsumen, termasuk kombinasi kandidat dengan rilis saudara sebelumnya bila tersedia. Kegagalan bersama menahan promosi versi BTE. Kegagalan adapter opsional yang terisolasi menahan produk yang mewajibkannya. Jangan mengaktifkan kemampuan yang gagal atau menurunkan P0 diam-diam. Pemulihan memakai paket dan skema yang kompatibel serta rekonsiliasi ulang. Tidak perlu merilis kedua aplikasi bersamaan.

| Keputusan yang perlu ditinjau | Usulan dan konsekuensi |
|---|---|
| Acuan platform dan backend native | Mulai dengan macOS Apple Silicon. Jika FFI, distribusi atau validasi TLS gagal, tahan rilis terdampak sampai ada bukti baru |
| Matriks provider | Gunakan AWS, MinIO, R2 dan GCS sesuai gerbang produk. Pembatasan izin dan biaya baca balik harus terlihat sebelum persetujuan |
| Koordinasi dan penghapusan | Validasi penanda reservasi lintas versi dan jaminan filesystem. Tanpa bukti, pertahankan sumber dan nonaktifkan tindakan berisiko |
| Batas memori serta throughput | Ukur dengan implementasi native yang dipilih. Perubahan target memerlukan hasil pengukuran dan persetujuan produk |

### Rujukan protokol untuk matriks dan pemulihan

Dokumentasi ditinjau 28 Desember 2026. Saat rilis, arsipkan versi rujukan yang sesuai dengan dependensi aktual.

- [FTP restart](https://www.rfc-editor.org/rfc/rfc3659), [FTPS](https://www.rfc-editor.org/rfc/rfc4217), [OpenSSH SFTP](https://man.openbsd.org/sftp) dan [pemeriksaan host key](https://man.openbsd.org/ssh_config#StrictHostKeyChecking).
- [S3 multipart](https://docs.aws.amazon.com/AmazonS3/latest/userguide/mpuoverview.html), [penyelesaian multipart](https://docs.aws.amazon.com/AmazonS3/latest/API/API_CompleteMultipartUpload.html), [integritas](https://docs.aws.amazon.com/AmazonS3/latest/userguide/checking-object-integrity-upload.html), [tulis bersyarat](https://docs.aws.amazon.com/AmazonS3/latest/userguide/conditional-writes.html), [CopyObject](https://docs.aws.amazon.com/AmazonS3/latest/API/API_CopyObject.html) dan [kompatibilitas R2](https://developers.cloudflare.com/r2/api/s3/api/).
- [GCS resumable](https://docs.cloud.google.com/storage/docs/resumable-uploads), [prasyarat](https://docs.cloud.google.com/storage/docs/request-preconditions), [validasi data](https://docs.cloud.google.com/storage/docs/data-validation), [rewrite](https://docs.cloud.google.com/storage/docs/json_api/v1/objects/rewrite), [WebDAV](https://www.rfc-editor.org/rfc/rfc4918) dan [SMB2](https://learn.microsoft.com/en-us/openspecs/windows_protocols/ms-smb2/eaa129d1-fca4-46b1-8ccd-b91f3e1d2d80).
