# Blood Transfer

Blood Transfer terdiri dari dua aplikasi desktop mandiri yang memakai **Blood Transfer Engine (BTE)**. **BDSM** mengelola unduhan dari web dan pengiriman hasilnya. **BTFS** memindahkan file yang sudah ada di komputer, server, atau penyimpanan cloud. Keduanya dapat dipasang secara terpisah dan memiliki akun serta antrean sendiri.

**Status pengembangan** · Target pertama adalah macOS di Apple Silicon. Saat ini proyek masih menguji kelayakan teknis. Gambar dan alur di bawah menggambarkan rancangan dalam dokumen kebutuhan produk (PRD). Kedua aplikasi belum siap rilis. Progres dapat dilihat di [rencana pengembangan](docs/scope/index.md) dan [laporan uji awal](docs/scope/001-root-kelayakan-macos/development-report.md).

## Blood Download Site Manager (BDSM)

BDSM dirancang untuk mengunduh file besar dari tautan publik atau akun yang diizinkan. Jika unduhan terputus, aplikasi memeriksa apakah file sumber masih sama dan server mendukung pengambilan bagian yang tersisa. Setelah file lokal lengkap dan terverifikasi, BDSM menyerahkannya ke BTE untuk dikirim ke satu atau beberapa tujuan.

![Rancangan antarmuka BDSM untuk memantau antrean dan progres unduhan](docs/bdsm.png)

Setiap file memiliki tiga status terpisah, yaitu status unduhan, hasil pengiriman per tujuan, dan status salinan lokal. Misalnya, jika pengiriman ke NAS berhasil tetapi koneksi ke S3 terputus, BDSM cukup melanjutkan pengiriman ke S3. File lokal tetap tersimpan sampai pemeriksaan akhir mengizinkan penghapusan.

[PRD BDSM](docs/bdsm.md) · [Kode aplikasi](apps/bdsm/)

## Blood Transfer File Service (BTFS)

BTFS dirancang untuk menyalin atau memindahkan file melalui dua panel. Kedua panel dapat membuka folder lokal, server, atau penyimpanan cloud. Pengguna memilih arah transfer dan meninjau rute, kebutuhan ruang lokal, serta perkiraan lalu lintas data sebelum memulai.

![Rancangan antarmuka BTFS dengan panel sumber dan tujuan berdampingan](docs/btfs.png)

Misalnya, saat menyalin 12 arsip dari SFTP ke Google Cloud Storage, BTFS memperkirakan ruang sementara berdasarkan cara transfer. Jika aplikasi menampung satu arsip sekaligus dan dapat membersihkannya setelah verifikasi, arsip terbesar 18 GB dengan cadangan 2 GB membutuhkan sedikitnya **20 GB ruang kosong**. Hasil transfer dicatat untuk setiap file.

[PRD BTFS](docs/btfs.md) · [Kode aplikasi](apps/btfs/)

## Blood Transfer Engine (BTE)

BTE adalah pustaka internal yang disertakan dalam setiap aplikasi. Dalam rancangan ini, aplikasi menangani pilihan pengguna dan BTE menjalankan transfer, mencatat kemajuan per tujuan, serta memverifikasi hasil. Setiap aplikasi menjalankan proses latar belakangnya sendiri tanpa memerlukan layanan pusat.

BTE memisahkan **keberhasilan pengiriman** dari **izin menghapus sumber**. Transfer dapat selesai sementara file asal tetap tersimpan, misalnya ketika BTE belum bisa memastikan bahwa file tersebut masih sama dengan versi yang dikirim.

[PRD BTE](docs/bte.md) · [Kode pustaka](packages/bte/) · [Komponen desktop bersama](shared/desktop/) · [Program uji tanpa antarmuka](apps/probe/)

## Uji kelayakan di macOS

Uji awal memeriksa pembukaan jendela kedua aplikasi, penyimpanan data SQLite setelah aplikasi dimulai ulang, serta pembacaan dan pembatalan operasi native. Uji ini belum mencakup transfer jaringan.

Lingkungan uji memerlukan Mac Apple Silicon dengan macOS 15 atau lebih baru, sesi grafis aktif, Blood 0.0.23, Command Line Tools, Python 3.9 atau lebih baru, dan SQLite CLI. Dari root repositori, jalankan perintah berikut.

```sh
python3 tests/macos/verify.py
```

[Panduan uji macOS](tests/macos/README.md) menjelaskan cara kerja pengujian, penggunaan folder sementara, dan batas verifikasi.

## Pemeriksaan workspace

Dari root checkout bersih di Mac Apple Silicon, gunakan Blood 0.0.23, Python 3.9+ dan Command Line Tools. Build desktop pertama memerlukan akses ke paket Blood di `package.lock`.

```sh
python3 tools/check.py
```

Perintah ini berhenti pada kegagalan pertama dengan status bukan nol. Contohnya, `FAIL [btfs] check` berarti pemeriksaan tipe BTFS gagal. Pilih satu jalur untuk diagnosis.

| Argumen | Cakupan |
|---|---|
| `bte` | Paket inti mandiri, luring, tanpa UI. Periksa tipe, lint dan jalankan tes tanpa cache hasil. |
| `bdsm` atau `btfs` | Periksa tipe, lint dan build satu host beserta desktop bersama. |
| `workspace` | Periksa tipe dan lint seluruh anggota dengan manifest asli, lalu build konsumen probe. |

Semua build memakai salinan sementara. Perubahan lock di salinan menggagalkan pemeriksaan. Bila keanggotaan atau dependensi berubah, perbarui juga daftar masukan di [skrip](tools/check.py). Ikuti [standar kode](AGENTS.md). Untuk menguji jendela dan restart gunakan [uji grafis terpisah](tests/macos/README.md).

## Kontrak transfer BTE

[Probe tanpa UI](apps/probe/main.blood) merakit konfigurasi adapter sendiri dan mencoba alias file nyata. Jalankan dari root dengan `blood run probe.main`. Kode keluar 0 mencakup pemeriksaan kontrak setelah dua baris progres pembacaan.

1. Cocokkan empat versi mayor melalui `bte.compatible`. Gunakan referensi stabil nonnol dalam namespace worker. Dua alias harus memiliki pasangan volume dan objek yang sama. Untuk nama baru gunakan volume, ID induk dan nama kanonik. Versi ini hanya menerima pembuatan bila nama terbukti kosong.
2. Panggil [preview](packages/bte/contract.blood) per tujuan dengan bukti baca dan tulis yang terikat pada rute. Waktu uji, batas kedaluwarsa dan waktu sekarang memakai satuan yang sama dari host. `None` berarti belum diketahui. `connections` di atas nol berarti rute membutuhkan jaringan. `bytes` juga menunjukkan kebutuhan ruang tujuan. `temporary` menunjukkan tambahan ruang staging.
3. Panggil [simulate](packages/bte/plan.blood) untuk anggaran bersama. Worker menyerialkan pencarian ID dan pemanggilan `freeze`. Berikan rencana sebelumnya jika ada. ID rencana sama dengan ID permintaan. Perubahan urutan tujuan juga mengubah muatan. Periksa ulang izin sebelum eksekusi.

[Spesifikasi 0001](docs/specs/bte/0001-kontrak-transfer.md) menjelaskan migrasi versi. Kontrak ini belum menyimpan pekerjaan atau mengirim data.
