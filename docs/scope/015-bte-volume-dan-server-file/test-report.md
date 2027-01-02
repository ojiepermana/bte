# 015 · Pengujian integrasi lokal

Penguji independen menjalankan pengujian sesudah [review](review-report.md) pada BTE cabang `main`, HEAD `9d8a34d2e83c57439274c18ec9543c6f62305a2e`. Checkout bersih saat mulai. `git diff --name-only 2eaed5b..HEAD` mencakup 21 berkas dan `git diff --check 2eaed5b..HEAD` keluar 0.

## Lingkungan dan cara mengulang

macOS 27.3.1 arm64, Blood 0.0.23, Apple Clang 21.0.0 dan Swift 6.4.4. Jalankan perintah dari root secara berurutan dengan Python 3.9.6 hingga `volume_operator.py`. Untuk WebDAV dan server, dahulukan `bin` dari prefix privat di `PATH`. Prefix pengujian memuat Python 3.12.16, libcurl 8.24.0, libssh2 1.11.1, pyftpdlib 2.2.0, pyOpenSSL 26.5.1, AsyncSSH 2.25.0, WsgiDAV 4.4.1 dan Cheroot 11.1.2. Siapkan sekitar 18 GiB untuk [uji besar](../../../tests/macos/servers/README.md). WebDAV dan server berjalan paralel setelah uji macOS lain selesai. Semua layanan mendengarkan di loopback dan memakai data sintetis di direktori sementara privat.

## Regresi integrasi

| Perintah | Harapan | Hasil pengamatan | Kode keluar |
|---|---|---|---|
| `python3 tools/check.py` | Inti lulus dan kedua host serta probe dapat dibangun | 35/35 uji inti lulus, lint bersih dan semua target berhasil | 0 |
| `python3 -B tests/macos/workspace.py` | Dua salinan HEAD terisolasi | Build kedua salinan lulus. Skrip mendeteksi kesalahan sintaks yang sengaja disisipkan pada tiap target | 0 |
| `python3 -B tests/macos/journal.py` | Pulihkan bagian yang sudah dicatat | Hanya tujuan 1 lanjut pada 72/100, sumber utuh | 0 |
| `python3 -B tests/macos/control.py` | Kendali dan pemulihan konsisten | Replay, jeda, penghentian saat publikasi, kuota dan 72 jam luring simulasi lulus | 0 |
| `python3 -B tests/macos/inventory.py` | Inventaris besar dapat dibatalkan dan revisi diperiksa | 9.301 entri, kedalaman 300, IPC maksimum 0,064 detik. Pembatalan dan revisi berubah ditangani | 0 |
| `python3 -B tests/macos/queue024.py` | Penjadwalan dan percobaan ulang pulih | Migrasi terputus, tiga unduhan, kuota, lima percobaan ulang serta pemulihan bagian lulus | 0 |
| `python3 -B tests/macos/reservations.py` | Reservasi tetap eksklusif | Balapan penulis, alias, slot hilang dan pemulihan setelah penghentian paksa lulus | 0 |
| `python3 -B tests/macos/local_copy.py` | Salinan tepat dan checkpoint konsisten | `cmp` cocok pada 134.217.728 byte. Lanjut dari 16 MiB setelah checkpoint dan 4 MiB setelah timer | 0 |

## AC-1 · Volume

| Perintah | Harapan | Hasil pengamatan | Kode keluar |
|---|---|---|---|
| `python3 -B tests/macos/volumes.py` | Periksa hak, pemilik dan isi pada dua arah | Daftar, unggah, unduh, penolakan pengganti dan prefiks rusak, baca ulang serta pemulihan citra APFS lulus | 0 |
| `python3 -B tests/macos/volume_operator.py` | Tolak lokasi biasa sebelum menulis, tahan saat lepas dan batasi pembersihan | Kedua profil menolak folder biasa sebelum pembuatan direktori. Citra privat lanjut dua arah setelah pasang ulang. Saat masih terpasang, bagian 1 MiB dipertahankan. Symlink dan citra pengganti ditolak, berkas asing utuh | 0 |
| `python3 -B tests/macos/volume_network.py` | Cegah mutasi saat WebDAV lepas dan validasi ulang jurnal saat kembali | Dua pelepasan berhasil. Kedua arah tertahan pada 1 MiB tanpa perubahan jurnal, isi atau direktori pengganti. Sesudah sambung, identitas atau revisi berbeda menahan kedua jurnal asli tanpa mutasi. Persetujuan baru di pohon terpisah berhasil dua arah | 0 |

SHA-256 sumber unduhan yang dibaca ulang dari APFS dan WebDAV adalah `a9f7bf5ffac8d6d5a04e688fa57afb507148d53816f8282f5a2e077199e8ec0d`. Jalur operator memakai callback untuk memasang dua citra privat. macOS memperingatkan bahwa sintaks `hdiutil` untuk membuat, memasang dan melepas citra mulai ditinggalkan. Ketiganya berhasil pada versi ini.

## AC-2 sampai AC-5 · Server loopback

Uji biasa memakai `python3 -B tests/macos/servers/loopback.py` (keluar 0). Setiap protokol menyelesaikan daftar dan pemindahan biner 4.194.439 byte dua arah. Probe memeriksa bagian pada offset 163.841, menolak prefiks atau ekor berubah dan menahan lanjut tanpa bukti kemampuan arah terkait. Profil hanya baca menuntaskan pengukuran unduhan dan menolak unggahan sebelum kontak.

| Kriteria | Harapan | Hasil pengamatan | Kode keluar |
|---|---|---|---|
| AC-2 | FTP terbatas ke profil uji yang sudah diperingatkan dan disetujui. Ukur lanjut tiap arah | Produksi, peringatan kosong dan izin kedaluwarsa ditahan sebelum kontak. Penolakan REST dan APPE diuji terpisah. Transfer terputus lanjut pada 171.512 byte unggah dan 278.112 byte unduh | 0 |
| AC-3 | FTPS melindungi kontrol serta data dan menolak penurunan proteksi | AUTH, PROT dan STOR tercatat. CA asing, nama salah, penolakan PROT dan layanan polos ditolak. Lanjut unggah dan unduh pada 196.608 serta 262.144 byte | 0 |
| AC-4 | SFTP menolak kunci berubah sebelum autentikasi dan memeriksa seluruh sumber | Kunci hilang dan pengganti ditolak. Perubahan ekor dengan prefiks sama menahan penulisan. Lanjut pada 262.144 serta 272.992 byte. Aliran macet berhenti setelah 61,35 detik dengan 30.000 byte untuk rekonsiliasi, pekerjaan lain selesai dan handle aktif nol | 0 |
| AC-5 | Transfer lebih dari 4 GiB dua arah, batalkan satu pekerjaan saat pekerjaan lain aktif dan tutup semua handle | `python3 -B tests/macos/servers/loopback.py --large` menyelesaikan enam transfer. Setiap arah memverifikasi 4.295.103.875 byte, dengan pembacaan ulang dan perbandingan biner. Enam pembatalan mencatat nol handle aktif dan probe selesai normal | 0 |

| Protokol | Unggah (detik) | Unduh (detik) | Posisi pekerjaan yang dibatalkan saat unggah / unduh (byte) |
|---|---:|---:|---:|
| SFTP | 41,41 | 35,31 | 65.536 / 76.384 |
| FTP | 2,02 | 2,14 | 65.536 / 65.536 |
| FTPS | 6,65 | 6,69 | 65.536 / 65.536 |

## Kualifikasi akhir

Gerbang pengujian lokal lulus. Hasil AC-2 hingga AC-5 berlaku untuk build dan endpoint privat yang diuji. AC-1 tetap terbuka untuk disk eksternal fisik dan NAS terpasang. Operator memerlukan dua lokasi khusus uji, hak eksklusif serta identitas yang stabil. Ikuti [prosedur per profil](resume-report.md#cara-mengulang-ac-1) untuk melepas dan memasang kembali saat unggah serta unduh mencapai 1 MiB. Rekam penolakan tanpa mutasi saat lepas, lalu verifikasi isi kedua arah pada perangkat asli. WebDAV kali ini membuktikan penahanan saat identitas atau revisi berubah. Kelanjutan dengan jurnal lama dan identitas stabil terbukti pada citra APFS. Kualifikasi perangkat dan persetujuan rilis masih tertunda.
