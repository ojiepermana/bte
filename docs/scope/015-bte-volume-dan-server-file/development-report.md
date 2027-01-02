# 015 · Bukti pengembangan adapter

**Riwayat sebelum pemisahan tahap** BLOCKED pada AC-1. Tiga fitur dalam pengembangan, belum ada kelulusan produk. Baseline main 8c5bb5adfb5ad8ff05c07016f6a3601784dd7717. [Kontrak](../../specs/bte/0006-volume-dan-server.md) dan [rincian scope](../015-bte-volume-dan-server-file.md).

## Lingkungan dan pembagian

macOS 27.3.1 arm64, Blood 0.0.23, Swift dan Clang. Data sintetis dalam direktori sementara privat. Leader Astra medium menulis spesifikasi, kebijakan Blood dan adapter volume. Architect Astra xhigh memeriksa batas dan Sol high memeriksa silang. Developer Astra high mengerjakan adapter server sebagai tugas terkoordinasi terpisah. Debugger Sol high menguji diagnosis citra dalam salinan privat. Seluruh pembantu memakai mode subagent. Identitas diverifikasi lewat turn_context Codex.

## Bukti lokal

* `python3 tools/check.py` keluar 0. Lint bersih dan 35 uji Blood lulus. Build kedua host dan probe berhasil.
* `python3 tests/macos/volumes.py` menguji [adapter volume](../../../shared/macos/volumes/Volume.swift) dengan citra APFS privat. Lihat [diagnosis klasifikasi citra](bugs/BUG-001.md). Profil fixtureImage hanya tersedia pada kompilasi uji.
* [Petunjuk server](../../../tests/macos/servers/README.md) mencatat dependensi privat dan cara menjalankan [probe](../../../tests/macos/servers/loopback.py) dengan [adapter C](../../../shared/macos/servers/Server.c). libcurl sistem tidak menyediakan SFTP.

## AC-2 sampai AC-5

`python tests/macos/servers/loopback.py` dan `python tests/macos/servers/loopback.py --large` keluar 0 pada prefix privat Python 3.12, libcurl 8.24.0 dan libssh2 1.11.1. Server pyftpdlib dan AsyncSSH mendengarkan di loopback. Ini lalu lintas protokol nyata tanpa akun luar. Hasil tidak mengesahkan instalasi pengguna atau paket rilis.

| Protokol | Unggah dan verifikasi | Unduh dan verifikasi | Posisi batal paralel saat unggah dan unduh |
|---|---|---|---|
| FTP | 2,14 detik | 2,39 detik | 65.536 dan 65.536 byte |
| FTPS | 6,43 detik | 6,65 detik | 65.536 dan 65.536 byte |
| SFTP | 43,02 detik | 34,00 detik | 65.536 dan 76.384 byte |

Setiap aliran utama mencapai posisi 4.295.103.875 byte. Baca balik membandingkan seluruh isi. Setiap unduhan beserta verifikasi menerima 8.590.207.750 byte. Pekerjaan kedua dibatalkan ketika pekerjaan pertama sudah mentransfer data. Tidak ada handle tersisa pada enam batch. Angka waktu berasal dari pengulangan Leader dan mencakup layanan lokal.

Uji kecil memeriksa daftar, transfer biner, sambung pada offset 163.841, interupsi kedua arah dan penolakan prefiks rusak atau ekor berubah. FTP menahan produksi, peringatan yang hilang dan persetujuan basi. Penolakan REST dan APPE diuji terpisah. FTPS menolak CA asing, nama salah, penolakan PROT dan server polos. SFTP menolak kunci berubah sebelum autentikasi. Bukti restart terpisah dari uji aliran besar.

## Batas penerimaan

[Panduan operator dan bukti fixture AC-1](resume-report.md) mencakup `--external` dan `--mounted`. Kedua opsi memerlukan operator untuk melepas dan memasang kembali perangkat uji setelah checkpoint unggah dan unduh. Kedua profil perangkat tetap belum terkualifikasi.

Pada tahap lama, gate DEVELOP menunggu AC-1. Ketika itu review independen dan pengujian akhir belum terbuka. Jangan menerbitkan perubahan sebelum kedua gate itu lulus. Untuk kembali ke kondisi aman, hentikan pemanggilan adapter, biarkan jurnal dan bagian tetap utuh sampai diperiksa.

## Reproduksi volume dan regresi

* `python3 tests/macos/volumes.py` keluar 0. Berkas 2.560.256 byte terhenti setelah 1 MiB. Saat citra dilepas, percobaan ditahan dan tidak ada folder pengganti. Citra kedua pada titik mount yang sama juga ditolak. Setelah citra yang benar kembali, penggantian induk, bagian asing, prefiks rusak serta hilangnya kendali atau hak tulis menahan kerja. Daftar dan baca balik kedua arah cocok dengan SHA256 di BUG-001.
* `python3 tests/macos/workspace.py` keluar 0 pada 8edc9d0. Dua klon bersih lolos seluruh target. Kasus negatif merusak satu target di salinan privat dan memeriksa isolasi. Uji inti luring kembali lulus setelah host dihapus di salinan itu.
* Percobaan SMB loopback tidak berhasil memasang share. WebDAV memerlukan waktu pemasangan sekitar 91 detik. Saat pemasangan itu belum selesai, pembacaan metadata volume oleh Foundation sempat melampaui batas 45 detik. Jalankan uji citra dan jaringan secara berurutan. Harness melepas mount yang dibuatnya sendiri.
* `python3 tests/macos/volume_network.py` (skrip dijalankan dengan Python 3.12 di lingkungan privat dengan wsgidav 4.4.1 dan cheroot 11.1.2 di PATH) keluar 0. Share WebDAV di 127.0.0.1 terpasang di macOS, dilepas dua kali, lalu dibersihkan. Kedua operasi saat lepas menghasilkan held reconcile tanpa folder pengganti. Setelah pemasangan kedua, isi cocok dengan salinan lokal. Operasi baru berhasil di pohon privat baru. Ini bukti sistem berkas jaringan loopback. Identitas dan jaminan penguncian perangkat NAS lain belum diuji.
* Pemeriksaan akhir `diskutil list external physical` tidak menemukan disk eksternal. Tidak tersedia NAS uji terpisah yang boleh ditulis dan dilepas. Tidak ada akun pribadi atau produksi dipakai. Lanjutkan AC-1 ketika kedua profil uji tersedia.

## Riwayat lokal

| SHA | Tugas | Hasil |
|---|---|---|
| 61a36be | design | Keputusan dan kriteria 0006 |
| 1f2ca36 | design | Mulai pengerjaan tiga fitur |
| 4126c83 | providers | Izin sesi dan checkpoint Blood beserta uji |
| db64f57 | providers | Adapter libcurl dan layanan uji |
| 8edc9d0 | providers | Volume dan perbaikan klasifikasi BUG-001 |
| 6030ac0 | providers | Uji putus sambung mount jaringan lokal |

## Validasi ulang pada integrasi 093eea9

Gate lokal menggantikan batas lama untuk pengembangan sesuai [instruksi tahap baru](../015-bte-volume-dan-server-file.md). Kualifikasi perangkat AC-1 masih terbuka. Sumber di atas 2eaed5b identik dengan adapter dan probe dari arsip. Tidak ada pengaktifan di aplikasi produksi.

* `python3 tools/check.py` dan `python3 -B tests/macos/workspace.py` keluar 0. Seluruh target termasuk 35 uji Blood serta dua klon bersih lulus.
* `python3 -B tests/macos/volumes.py` dan `python3 -B tests/macos/volume_operator.py` keluar 0. Kedua checkpoint APFS dipertahankan, volume asing dan folder biasa ditolak. Hasil SHA256 sama dengan BUG-001.
* Developer Astra high menjalankan `tests/macos/servers/loopback.py` dengan Python privat, tanpa opsi dan dengan `--large`. Keduanya keluar 0. AC-2 hingga AC-5 mencakup penolakan izin, TLS dan kunci salah, interupsi, restart baca dan tulis pada 163.841, isi berbeda serta enam pembatalan paralel. Setiap aliran utama memverifikasi 4.295.103.875 byte, nol handle aktif. Waktu unggah dan unduh FTP 2,05 dan 2,25 detik, FTPS 6,43 dan 6,70 detik, SFTP 47,95 dan 39,51 detik.
* Regresi jurnal, kendali dan inventaris keluar 0. Percobaan pertama queue024.py bersamaan dengan pemasangan WebDAV gagal pada login_wait dengan unavailable. Penyebab belum dipastikan.
* `python3 -B tests/macos/volume_network.py` dengan WsgiDAV privat di PATH keluar 0. Mount jaringan loopback dilepas dua kali, hasil cocok setelah koneksi kembali. `python3 -Bu tests/macos/queue024.py` setelah pelepasan lulus, termasuk login_wait dan batas lima retry. Jalankan regresi host terpisah dari pemasangan WebDAV.

Kualifikasi akhir hanya menunda bagian AC-1 yang memerlukan operator, disk eksternal fisik dan NAS privat. Prosedur, kondisi penolakan dan pemetaan commit ada di [laporan integrasi](resume-report.md). Pengujian lokal tidak memberi izin produksi.

## Pengulangan setelah review 6ee4a40

Dua temuan mayor dan satu minor mengembalikan tugas ke pengembangan. Developer Astra high mengonfirmasi temuan. Debugger Sol high memperbaiki server dan presisi metadata fixture. Leader Astra menambahkan uji checkpoint WebDAV dua arah. Penulis sumber mencakup Astra dan Sol.

* bbde085 · [BUG-002](bugs/BUG-002.md). Developer mengulang loopback.py biasa dan --large, keduanya keluar 0. Tiga protokol menahan unggah tanpa izin sebelum kontak dan memverifikasi restart profil hanya baca. SFTP diam setelah 30.000 byte, berhenti pada 61,61 detik dengan rekonsiliasi dan pekerjaan kedua berhasil. Enam aliran besar memverifikasi masing-masing 4.295.103.875 byte dengan pembatalan rekan dan nol handle tersisa.
* d6f767f · [BUG-003](bugs/BUG-003.md). Leader mengulang volumes.py, volume_operator.py dan volume_network.py secara berurutan, semuanya keluar 0. WebDAV menahan dua checkpoint 1 MiB tanpa mutasi atau folder pengganti. Pemasangan ulang mengubah bukti identitas atau revisi, sehingga kedua jurnal lama tetap ditahan tanpa mutasi. Percobaan baru terpisah lulus dua arah. Pada citra APFS, jurnal semula berhasil dilanjutkan. Keduanya masih bukti lokal.
