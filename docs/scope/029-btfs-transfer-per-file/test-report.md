# 029 · Bukti pengujian lokal

## Integrasi pada 48bf348

Tester independen Sol 6.2 medium pada 48bf348bd5e914218c6895654ad7c42612233863 menjalankan perintah berikut secara serial dengan umask 077. Seluruhnya keluar 0.

* `BLOOD_NO_VERDICT_CACHE=1 python3 tools/check.py` lulus untuk BTE 66/66, BDSM, BTFS dan workspace. Blood memakai cache build bawaan dan mengabaikan direktori .blood setempat sebagai penyimpanan workspace.
* `python3 -Bu tests/macos/transfer.py` lulus untuk TF07, TF10, TF11, TF13 dan TF18. Proses kedua hanya menambah 28 byte pada tujuan kedua. SFTP sudah selesai dan tidak dikirim ulang. Pengujian juga memeriksa penerimaan parsial sebelum commit, batas waktu dari AppKit dan pelepasan komitmen Salin.
* `python3 -Bu tests/macos/workspace.py` memeriksa dua salinan HEAD. Tiga kesalahan sintaks yang disengaja ditolak.
* `git diff --check 04840d4 HEAD` lulus.

### Regresi gabungan

Leader memakai macOS arm64, fixture sintetis privat, SQLite sistem, port loopback dinamis dan data sementara. Perintah dimulai pada berkas yang cocok dengan commit integrasi dan selesai tanpa perubahan kode. Jalankan dari root dengan `python3 -Bu tests/macos/<nama>.py`, MINIO_BIN dari .blood/053/minio dan Python privat .blood/022/deps/bin/python untuk server file dan WebDAV. Seluruh baris keluar 0.

| Skrip | Hasil |
|---|---|
| transfer, source, reservations, source_network | Jurnal, hak baca lintas pemilik, penggantian sumber dan percobaan ulang hapus. SFTP dan MinIO lokal setelah 9 bagian dari 100 MiB menghasilkan 1/2 lalu 2/2 dengan satu unggahan SFTP dan satu versi objek. Jeda dan batal juga lulus. |
| journal, control, inventory, local_copy | Posisi 72/100, kendali dan pemulihan, inventaris 9.301 entri sedalam 300 tingkat, benturan hak, revisi dan slot. |
| file_worker, panels, connections, verify_dependencies, verify | Migrasi, pemulihan, penolakan izin, kedua jendela dan dua AX complete. Suite workspace 72/72. |
| locations --large --minio dengan S3_LARGE=1 | Sepuluh jenis lokasi dua arah hingga 4.294.967.313 byte. Konflik generasi GCS loopback tertahan. MinIO 4.294.967.297 byte, 513 bagian unik, satu finalisasi dan SHA256 cocok. |
| servers/loopback --btfs dengan dan tanpa --large | FTP, FTPS dan SFTP masing masing mengirim serta membaca balik 4.295.103.875 byte. Pembatalan paralel terisolasi. |
| s3, gcs, server_copy, staging, executor, p2 | Rekonsiliasi, konflik versi dan pemeriksaan izin, satu GET staging, restart eksekutor dan empat adapter lokal. |
| volumes dengan BTFS_VOLUME=1 | APFS privat, putus sambung dan pembacaan balik. hdiutil memperingatkan perubahan sintaks attach dan detach. |
| volume_network dengan BTFS_VOLUME=1 | WebDAV lokal dilepas dua kali. Kedua arah tertahan pada 1 MiB ketika luring. Identitas atau revisi pengganti ditolak tanpa mutasi. |

Gerbang akun, endpoint dan perangkat eksternal tetap terbuka. Bukti jaringan SFTP dan MinIO berasal dari source_network.py. Probe host 029 memakai fixture disk dan QualificationStore.

## Riwayat arsip

## Lingkungan dan isolasi

macOS arm64, Swift 6.4.4, Blood 0.0.23, Clang dan SQLite sistem. Semua data sintetis. Profil, jurnal, direktori kerja dan port layanan bersifat sementara dan privat. Gunakan umask 077. Kecuali disebutkan lain, jalankan skrip dari root dengan `python3 -Bu tests/macos/<nama>.py`. MinIO lokal RELEASE.2025-10-15T17-29-55Z melalui MINIO_BIN. Untuk SFTP dan WebDAV gunakan Python 3.12 dan dependensi privat [022](../022-btfs-lokasi-dan-objek/test-report.md).

## Perilaku teramati

| Kasus | Pemeriksaan dan hasil |
|---|---|
| AC1, TF07 | transfer.py menggerakkan kontrol AppKit. Pilihan folder bersama anak dan tujuan berulang menghasilkan 2 file unik, 137 byte dan 274 byte untuk dua tujuan. Salin melalui QualificationStore 022 menahan dua rute file yang berubah. File saudara mencapai 2/2 dan kedua sumber tetap ada. Kapasitas kurang atau hak hilang menghasilkan nol byte keluar. |
| AC1, TF11 | Proses pertama menampilkan 1 dari 2 dan menyisakan 72 byte privat pada tujuan kedua. Proses baru melanjutkan 28 byte saja, nol byte SFTP, kemudian menghapus hanya file yang memenuhi syarat. Ini memakai fixture disk. Uji adapter terpisah source_network.py dengan SFTP dan MinIO loopback mengukur 9 bagian dari 100 MiB sebelum SIGKILL, 13 bagian unik sesudah pemulihan, satu unggahan SFTP dan satu versi S3. Jeda dan batal juga diuji. |
| AC2, TF10 | Respons akhir sengaja hilang pada tiga profil disk AWS, MinIO, R2. Periksa hasil mengadopsi bukti tanpa unggah kedua. GCS basi tertahan. locations.py --large --minio dengan S3_LARGE=1 menguji dua arah untuk sepuluh jenis lokasi sintetis hingga 4.294.967.313 byte dan konflik generasi GCS loopback. MinIO lokal memeriksa 4.294.967.297 byte dengan 513 bagian unik, satu finalisasi dan SHA256 cocok. |
| AC2, TF13 | Saat kendali eksklusif tidak tersedia panel menawarkan Salin saja. Pembaca lain menahan pindah walau komitmen Salin sudah dilepas. Setelah restart bukti pelepasan tetap sah. reservations.py serta inventory.py memeriksa benturan hak, slot tujuan, mutasi dan klaim tersisa setelah SIGKILL. |
| AC2, TF18 | transfer.py dan source.py menahan pengganti sumber, tujuan hilang dan revisi berubah. Uji panel satu jam menahan sampai tepat 3.600.000 milidetik. Batal retensi mempertahankan sumber. Retry hapus tidak mengirim lagi. Kegagalan persetujuan sesudah satu klaim dan SIGKILL sesudah penanda sebelum COMMIT tidak meninggalkan klaim aktif. Kedua file menerima hak eksklusif pada proses berikut. |

## Batas kualifikasi

Endpoint AWS, R2, GCS, SFTP dan MinIO sasaran, NAS serta disk fisik memerlukan bukti lingkungan sebenarnya. Ulangi putus 72 persen, hilangkan respons final, periksa jumlah versi, ganti generasi serta cabut akses sebelum tenggat. Tidak ada akun atau perangkat eksternal yang dipakai. Kedua AC produk tetap terbuka.

## Regresi oleh Leader

Semua perintah berikut keluar 0 pada pelaksanaan yang diterima. Pengujian dimulai saat pengembangan. Setelah perubahan akhir pada SourceCleanup, Leader mengulang transfer.py, source.py, reservations.py dan source_network.py pada kode 28931f9. Pemeriksaan layanan, staging, inventaris dan panel memakai kode masing masing yang tidak berubah sesudah uji.

| Perintah | Hasil |
|---|---|
| transfer.py, source.py, reservations.py, source_network.py | Kedua AC lokal di atas. Pemulihan niat hapus, pembaca lain, rencana campuran, jejak klaim dan pengulangan perintah diperiksa. |
| locations.py --large --minio, servers/loopback.py --btfs | Uji besar lokasi serta layanan loopback FTP, FTPS dan SFTP. Lanjutkan dua arah, periksa isi dan tolak identitas yang berubah. |
| s3.py, gcs.py, server_copy.py, staging.py, executor.py | Respons hilang, perubahan profil dan generasi, integritas, izin, replay dan kompetisi publikasi ditangani. |
| volumes.py, volume_network.py dengan BTFS_VOLUME=1 | APFS privat dan WebDAV lokal. Dua kali lepas dan sambung. Kedua arah tertahan tanpa mutasi saat revisi berubah. |
| inventory.py, journal.py, local_copy.py, control.py | Inventaris 9.301 entri hingga kedalaman 300, pembatalan parsial, jurnal 72/100, reservasi dan kendali. |
| file_worker.py, panels.py, connections.py, verify_dependencies.py, verify.py | Migrasi dan restart worker, akses, panel dan kedua jendela. 61/61 lulus dengan dua hasil AX complete. |

Saat volume WebDAV dipasang, Swift menunggu informasi volume. Leader menghentikan kompilasi fixture pertama dan menjalankan kembali volume_network.py. Saat pengulangan ini file_worker, panels, connections dan verify mengalami timeout atau kegagalan desktop. Keempatnya lulus setelah mount dilepas dan dijalankan serial tanpa perubahan batas waktu. Tidak ada tes yang dilewati akibat gangguan ini.

## Tester independen

Sol 6.2 medium pada 28931f9ddc875d8bcd23d92449f142f20d55759c menjalankan tiga perintah secara serial. Semuanya keluar 0. Status Git sebelum dan sesudah sama.

* `BLOOD_NO_VERDICT_CACHE=1 python3 tools/check.py` lulus untuk BTE 55/55, BDSM, BTFS dan workspace. Lint bersih.
* `python3 -Bu tests/macos/transfer.py` mengulang kedua AC lokal termasuk restart, batas retensi, pelepasan Salin dan SIGKILL sebelum commit.
* `python3 -Bu tests/macos/workspace.py` lulus pada dua salinan HEAD bersih. Injeksi kesalahan sintaks terdeteksi, host saudara tetap lulus dan inti mandiri lulus 55/55.
