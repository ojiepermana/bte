# 038 · Hasil integrasi pada basis 023

Sumber 8e9c682ba1123e4364f3561af121e738eb2f2b99, review 3a39447. Pemeriksaan atas 8d9fac6..3a39447 bersih. Hanya laporan review berubah setelah implementasi. macOS 27.3.1 arm64, Blood 0.0.23, Python 3.12.16 untuk adapter, MinIO lokal dan Azurite 3.35.0. Semua lingkungan memakai data sintetis dan direktori sementara privat.

## Bukti lokal baru

| Perintah | Exit | Hasil integrasi |
|---|---|---|
| `python3 tools/check.py` | 0 | 43/43 BTE, lint dan empat target lulus. Tester Sol mengulang pada 3a39447 |
| `PYTHONPATH=. .blood/038/venv/bin/python -Bu tests/macos/p1/matrix.py` | 0 | 7/7 sebelum dan sesudah review. Matriks di bagian historis tetap berlaku dan diuji ulang pada sumber gabungan |
| `python3 -B tests/macos/workspace.py` | 0 | Dua salinan bersih, kegagalan sintaks disengaja pada kedua host dan inti dikenali, host saudara tetap lulus |
| `BLOOD_NO_VERDICT_CACHE=1 python3 -B tests/macos/verify.py` | 0 | 49/49 tanpa cache, 87 referensi probe, dua host demo restart dan dua AX complete |

Regresi tambahan di bawah memakai `python3 -Bu` pada skrip di tests/macos. Perintah jaringan memakai [prefix privat 015](../../../tests/macos/servers/README.md) untuk Python dan libcurl, WsgiDAV di PATH untuk volume jaringan, serta MINIO_BIN lokal untuk S3.

* source.py dan source_network.py menguji keputusan sumber 023. Pada 100 MiB, pemulihan setelah 9 dari 13 bagian menghasilkan satu kiriman SFTP dan satu versi S3. Jeda dan batal juga diuji. Bukti cleanup 038 tidak memberi hak hapus sumber.
* control.py, reservations.py, local_copy.py, s3.py, verify_dependencies.py dan journal.py menguji konflik dan pemulihan, tiga uji graf, versi MinIO serta resume tujuan kedua pada 72/100.
* servers/loopback.py menguji FTP, FTPS dan SFTP dua arah, prefiks asing, aliran terputus, koneksi diam dan pembatalan peer. volumes.py dan volume_operator.py menguji citra APFS, pergantian volume dan perlindungan berkas asing.
* volume_network.py melepas volume WebDAV privat dua kali, menyambungkan kembali serta memeriksa bahwa perubahan identitas menahan operasi. Ini pengujian terpisah dari WebDAV langsung.

Seluruh perintah tambahan keluar 0. Tester menjalankan uji luring tambahan dengan 98 penolakan sebelum akses adapter, dua rekonsiliasi, revisi asing dan satu pembersihan per adapter sintetis. Pemeriksaan Git dan perbandingan sumber juga keluar 0. Leader menjalankan matriks, dua klon, host demo dan regresi jaringan. Opsi file besar tidak diaktifkan saat integrasi.

AC-1 sampai AC-4 lulus pada lingkup lokal [0009](../../specs/bte/0009-adapter-p1.md). [Kualifikasi akhir per AC](../038-bte-adapter-tambahan.md#kualifikasi-akhir) tetap terbuka. IAM nyata, perangkat terlindung, tenant penyedia dan konkurensi eksternal tidak diuji. Jumlah tes arsip berikut hanya berlaku untuk basis sebelum 023.

---

## Bukti historis checkout 038 sebelum integrasi

# 038 · Pengujian pengembangan lokal

Sumber 2941532a884d6b02dd7ba3abb224cb4c93d27365 pada main. macOS 27.3.1 arm64, Blood 0.0.23, Python 3.12.16 untuk adapter. [Penyiapan dan dependensi](development-report.md). Akar datar eksklusif, port dinamis di loopback, SQLite privat, berkas sintetis 358.400 byte. Tidak ada akun layanan eksternal.

## Matriks

| AC | Jalur | Daftar, baca dan tulis | Lanjut baca | Lanjut tulis | Versi dan hasil |
|---|---|---|---|---|---|
| 2 | WebDAV WsgiDAV | Lulus | Range | Ditolak | ETag, PUT eksklusif dan DELETE bersyarat |
| 2 | SMB2 Impacket | Lulus | Seek | Prefiks, sambung lalu rename | Identitas file, waktu dan ukuran, pemeriksaan byte di share eksklusif |
| 3 | Drive HTTP sintetis | Lulus | Range | 256 KiB, 308 lalu staging | ID dan versi, pemindahan setelah pemeriksaan byte |
| 3 | OneDrive HTTP sintetis | Lulus | Range | 320 KiB dan nextExpectedRanges | ID dan eTag, pemindahan bersyarat |
| 3 | Dropbox HTTP sintetis | Lulus | Range | Dua sesi dan cursor terpisah | rev dan move_v2 tanpa penggantian nama otomatis |
| 3 | B2 HTTP sintetis | Lulus | Range | Ditolak | fileId, SHA1 unggahan dan SHA256 hasil |
| 3 | Azure Blob Azurite | Lulus | Range | Blok sementara di kontainer terpisah | eTag dan salinan bersyarat setelah verifikasi |

AC-1. Semua jalur menolak produksi, akun dan akar berbeda, bukti kedaluwarsa, izin tidak lengkap, tujuan Site dan nama di luar subset. Uji batas lokal menolak 121 karakter, nama perangkat dan traversal. Hak baca Site tetap berlaku. Hapus hasil cloud ditolak.

AC-2. WebDAV dan SMB menolak pembuatan langsung pada nama terpakai, mempertahankan byte asli dan membersihkan hasil milik sendiri. Proses anak mati dengan SIGKILL sesudah server membuat objek dan sebelum jurnal menerima tanda terima. Dua pembukaan jurnal tidak mengklaim atau menghapus hasil.

AC-3. Ketujuh jalur memeriksa SHA256 hasil penuh, prefiks baca salah dan revisi asing. Empat peer HTTP menguji daftar terpotong, nama ganda dan revisi berubah saat baca. Drive juga menolak pencarian tidak lengkap. Prefiks rusak dengan ukuran sama pada empat jalur cloud yang mendukung lanjut tulis tidak mengubah inventaris tujuan. Sisa staging yang belum pasti perlu pemeriksaan operator.

AC-4. Setiap jalur menyisipkan putus setelah respons transport dan mengamati satu pemanggilan create setelah dua rekonsiliasi. Objek pesaing dengan isi identik tidak diadopsi. Tanpa tanda terima, hasil tetap uncertain. Injeksi ini tidak menyimulasikan semua kegagalan jaringan nyata.

## Kualifikasi yang belum dijalankan

[Prasyarat dan prosedur per AC](../038-bte-adapter-tambahan.md#kualifikasi-akhir) tetap terbuka. AC-1 memerlukan hak akun layanan nyata. AC-2 memerlukan pasangan server terlindung di perangkat lain. AC-3 memerlukan tenant uji tiap penyedia untuk sesi, kuota, nama dan versi nyata. AC-4 memerlukan penulis independen serta inspeksi versi layanan. Bukti lokal tidak mengizinkan aktivasi produk.

## Perintah dan hasil

Sol menguji build dan inti secara independen. Astra menjalankan loopback, pengujian dua klon dan regresi macOS. Selisih 2941532 sampai 006bdce hanya laporan review. Tidak ada perubahan sumber selama uji akhir.

| Perintah dari root | Exit | Pengamatan |
|---|---|---|
| `PYTHONPATH=. .blood/038/venv/bin/python -Bu tests/macos/p1/matrix.py` | 0 | 7 dari 7 jalur, termasuk pengulangan setelah tiga temuan review |
| `python3 tools/check.py` | 0 | 39 dari 39 tes BTE, lint dan build empat target lulus |
| `python3 -B tests/macos/workspace.py` | 0 | Dua klon bersih. Kesalahan sintaks yang disisipkan di kedua host dan inti terdeteksi sesuai harapan |
| `BLOOD_NO_VERDICT_CACHE=1 python3 -B tests/macos/verify.py` | 0 | 45 dari 45 tes tanpa cache, probe, restart SQLite, pemulihan jurnal dan aksesibilitas dua host demo |
| `python3 -B tests/macos/control.py` | 0 | Pause, jadwal, persaingan penulis dan pemulihan |
| `python3 -B tests/macos/reservations.py` | 0 | Konflik alias, penulis dan slot |
| `python3 -B tests/macos/local_copy.py` | 0 | Resume checkpoint, konflik dan isolasi beda satu byte |
| `MINIO_BIN="$PWD/.blood/038/minio" python3 -B tests/macos/s3.py` | 0 | MinIO lokal, rekonsiliasi satu versi, jaringan putus, hash dan konflik |
| `git diff --check 0dc2b69..HEAD` | 0 | Tidak ada kesalahan spasi |

Opsi regresi file besar tidak dipakai sesuai batas sesi. Hasil 7/7 menyatakan jalur lokal sesuai matriks, bukan tujuh layanan siap produksi.

Tester juga menjalankan dua pemeriksaan luring tambahan dengan exit 0 untuk izin, nama, ukuran, konflik saat lanjut, dua pemulihan tanpa mutasi, sesi Drive, rentang salah dan revisi DAV lemah, hilang atau ganda. Ini bukti tambahan di luar suite tersimpan.
