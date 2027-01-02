# 018 · Pengujian integrasi lokal, 2 Januari 2027

**Lulus untuk pengembangan lokal.** AWS S3 dan R2 masih menunggu kualifikasi. Kedua fitur tetap terbuka (0/2) dan aktivasi produksi tetap tertahan.

Tester independen menguji `main` pada `3b18fa9682faa8c4431db0172c2d6be650ed588b`. Sebelum uji, indeks dan direktori kerja bersih, termasuk pemeriksaan berkas baru. Rentang `820abca..3b18fa9` mencakup 22 berkas. `git diff --check 820abca..3b18fa9` keluar 0.

Lingkungan uji memakai macOS 27.3.1 arm64, Python 3.9.6, Blood 0.0.23, Apple Clang 21.0.0, Swift 6.4.4, SQLite 3.54.0 dan MinIO RELEASE.2025-10-15T17-29-55Z. Runner membuat data sintetis, direktori sementara privat, kredensial acak serta bucket berversi pada MinIO di 127.0.0.1. Kedua aplikasi memakai basis data demo sementara.

## Perintah dari root

| Perintah | Kode keluar | Hasil |
|---|---|---|
| `S3_LARGE=1 MINIO_BIN="$PWD/.blood/018/minio" python3 tests/macos/s3.py` | 0 | Probe Blood, Swift dan C berinteraksi dengan proses MinIO nyata di mesin uji. Semua skenario lokal selesai termasuk objek besar. |
| `python3 tools/check.py` | 0 | Keempat target lulus, lint bersih, 38 dari 38 tes inti dijalankan dan lulus. |
| `python3 tests/macos/workspace.py` | 0 | Dua klon HEAD bersih lulus. Kesalahan sintaks yang disengaja terdeteksi pada tiap host dan inti terisolasi. Host saudara tetap dapat dibangun. |
| `python3 tests/macos/verify.py` | 0 | 44 dari 44 tes lulus, 43 memakai cache. Probe memiliki 80 referensi ke BTE. Kedua host membuka jendela, membaca ulang SQLite dan menyelesaikan uji aksesibilitas. Jurnal pulih pada 72/100 untuk tujuan yang tertunda. |
| `BLOOD_NO_VERDICT_CACHE=1 blood test` | 0 | Semua 44 tes dijalankan ulang dan lulus tanpa cache hasil. |
| `python3 tests/macos/control.py` | 0 | Uji kontrol lulus termasuk restart, pembatalan, konflik, tiga hasil saat proses terputus, dua penulis dan batas jadwal. Sumber serta bagian asing terjaga. |

## Bukti per kriteria

| Kriteria | Pengamatan lokal | Kualifikasi tersisa |
|---|---|---|
| AC-1 | Daftar dan unduh 65.537 byte cocok dengan sampel. Izin baca yang ditolak dan target lokal yang sudah terisi menghentikan publikasi. Runner sandbox juga mencocokkan SHA256 sampel pada MinIO. | Ulangi daftar dan baca terpisah di AWS dan R2. |
| AC-2 | Setelah dua SIGKILL, objek 4.294.967.297 byte menghasilkan 513 nomor bagian unik, satu finalisasi dan SHA256 yang cocok. Kasus tiga bagian membaca lima halaman. Hilangnya pengakuan lokal dengan checksum cocok pulih tanpa PUT ganda. Checksum salah atau hilang menahan unggahan. BUG-004 lulus saat bagian kedua yang sudah diakui hilang dari daftar. Jurnal tetap sama, tanpa PUT tambahan atau finalisasi. | Buktikan restart file besar, urutan bagian dan versi pada AWS. |
| AC-3 | Penulis pesaing mendapat perlindungan kondisi tulis. HTTP 412 mempertahankan isinya. Satu byte berubah saat baca balik menghasilkan `isolated`. Tanpa izin baca balik, hasil normal `unverified`. Setelah ada izin, SHA256 penuh menghasilkan `verified`. Perubahan bukti terminal ditahan. | Cocokkan hash penuh di AWS dan pastikan pekerjaan kedua pada key yang sama menghasilkan konflik. |
| AC-4 | Relay lokal membuang respons, menyisipkan Error dalam HTTP 200 atau memotong XML. Tiap kasus mempertahankan niat, menahan pemulihan tanpa izin baca balik, lalu pulih dua kali dengan satu finalisasi, satu versi dan nol penanda hapus. Uji SIGKILL setelah respons juga menghasilkan satu versi. | Pada AWS, ulangi pemulihan setelah proses mati sebelum respons dipakai dan periksa riwayat versi. Gangguan relay hanya diuji di MinIO. |
| AC-5 | Sesi yang dibatalkan oleh fixture sebelum finalisasi diganti dan bagian pertama dikirim kembali. Niat ambigu, veto pembatalan, perubahan sumber dan perubahan profil menahan finalisasi. BUG-005 lulus dengan nol permintaan pada profil masa depan dan nol permintaan tambahan tepat saat kedaluwarsa setelah restart. Jurnal tetap sama. Tes inti membedakan efek rename dan hapus yang terbukti, belum terjadi, konflik atau belum pasti. | Keputusan inti selesai diuji secara lokal. Operasi rename dan hapus pada layanan eksternal berada di luar cakupan adapter ini. |

## Batas kualifikasi

Keluaran `minio sandbox` berasal dari MinIO lokal. AWS dan R2 belum dijalankan. [Prasyarat profil sintetis dan batas biaya](development-report.md#melanjutkan) berlaku untuk `python3 tests/macos/s3.py --sandbox aws` dan `python3 tests/macos/s3.py --sandbox r2`. AWS memerlukan bucket uji berversi, hak daftar versi, multipart bersyarat dan persetujuan biaya unggah serta baca balik. R2 hanya memerlukan daftar dan baca pada prefiks sintetis yang disiapkan. Bukti per layanan diperlukan sebelum menutup [scope 018](../018-bte-multipart-dan-rekonsiliasi.md).
