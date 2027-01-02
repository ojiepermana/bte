# Blood Transfer · Urutan kerja dan progres

## P0 macOS Apple Silicon

**39/81 fitur selesai (48,15%) · 35 scope · 52 kebutuhan.** BDSM dan BTFS belum siap rilis. Belum ada pengujian produk yang dinyatakan lulus.

**Pekerjaan aktif** Dua fitur [029](029-btfs-transfer-per-file.md) dalam kualifikasi lokal. Dua fitur [022](022-btfs-lokasi-dan-objek.md) dalam kualifikasi lokal. [025](025-bte-staging-lokal.md) selesai dengan [bukti staging lokal](025-bte-staging-lokal/final-report.md). Satu fitur [020](020-bte-transfer-gcs.md) dalam pengembangan lokal, kualifikasi GCS tertunda. Dua fitur [018](018-bte-multipart-dan-rekonsiliasi.md) dalam pengembangan lokal, kualifikasi AWS dan R2 tertunda. Dua fitur [016](016-bdsm-site-dan-akun.md) menunggu kualifikasi Dropbox resmi. Tiga fitur [015](015-bte-volume-dan-server-file.md) sedang dikembangkan. Kualifikasi disk eksternal dan NAS tetap terbuka. [001](001-root-kelayakan-macos.md) selesai dengan [bukti kelayakan](001-root-kelayakan-macos/final-report.md). [002](002-root-standar-workspace.md) selesai dengan [bukti pemeriksaan](002-root-standar-workspace/final-report.md). [003](003-bte-kontrak-transfer.md) selesai dengan [bukti kontrak](003-bte-kontrak-transfer/final-report.md). [004](004-bte-pencatatan-pekerjaan.md) selesai dengan [bukti pemulihan](004-bte-pencatatan-pekerjaan/final-report.md). [005](005-root-fondasi-desktop.md) selesai dengan [bukti desktop](005-root-fondasi-desktop/final-report.md). [006](006-bte-reservasi-dan-konflik.md) selesai dengan [bukti reservasi](006-bte-reservasi-dan-konflik/final-report.md). [007](007-bte-salin-lokal.md) selesai dengan [bukti salinan lokal](007-bte-salin-lokal/final-report.md). [008](008-bdsm-worker-unduhan.md) selesai dengan [bukti worker BDSM](008-bdsm-worker-unduhan/final-report.md). [009](009-btfs-worker-file.md) selesai dengan [bukti worker BTFS](009-btfs-worker-file/final-report.md). [010](010-bdsm-unduhan-pertama.md) selesai dengan [bukti unduhan publik](010-bdsm-unduhan-pertama/final-report.md). [011](011-btfs-salin-antarpanel.md) selesai dengan [bukti salinan antarpanel](011-btfs-salin-antarpanel/final-report.md). [012](012-bte-kendali-dan-jadwal.md) selesai dengan [bukti kendali dan jadwal](012-bte-kendali-dan-jadwal/final-report.md). [013](013-bdsm-segmen-dan-pemulihan.md) selesai dengan [bukti pemulihan HTTP](013-bdsm-segmen-dan-pemulihan/final-report.md). [014](014-btfs-izin-dan-koneksi.md) selesai dengan [bukti izin lokal](014-btfs-izin-dan-koneksi/final-report.md). [017](017-btfs-inventaris-dan-operasi-file.md) selesai dengan [bukti inventaris lokal](017-btfs-inventaris-dan-operasi-file/final-report.md). [024](024-bdsm-antrean-dan-batas-laju.md) selesai dengan [bukti antrean dan batas laju](024-bdsm-antrean-dan-batas-laju/final-report.md).

**Langkah pertama yang belum dicentang** `/develop Volume eksternal dan NAS terpasang` di [015](015-bte-volume-dan-server-file.md). Hasil 001 belum mengesahkan paket final atau B01 sampai B05.

**Tahap lanjutan** P1 mencapai 1/24 fitur (4,17%, 16 scope). [037](037-bte-aliran-antarremote/final-report.md) selesai di inti luring. P2 mencapai 1/13 fitur (7,69%, 11 scope). Dua fitur 038 dalam pengembangan lokal. Sisa 62 fitur berstatus `planned`. Penulisan scope tidak menambah progres produk.

[Urutan](#at-a-glance) · [Ringkasan pemilik](#ringkasan-pemilik) · [Kesiapan rilis](#kesiapan-rilis-macos) · [Keputusan](#keputusan-terbuka) · [Keterlacakan](#keterlacakan) · [Sesi berikutnya](#sesi-berikutnya)

**Build approach:** Tracer Bullet (rekomendasi). Setelah fondasi minimum, buktikan satu masukan nyata sampai hasil yang dapat diperiksa. Perluas alur yang sama saat ada bukti untuk kemampuan berikutnya.

**Workflow:** GA (rekomendasi). Risiko kehilangan file dan akses privat membenarkan verifikasi, pengujian, tinjauan oleh peninjau baru dan dokumentasi. Keterangan perintah di bawah hanya untuk sesi berikutnya.

### Jalur yang dapat berjalan paralel

* Setelah [002](002-root-standar-workspace.md), kontrak [003](003-bte-kontrak-transfer.md) dapat berjalan bersama komponen desktop [005](005-root-fondasi-desktop.md). Setelah [004](004-bte-pencatatan-pekerjaan.md), perlindungan file [006](006-bte-reservasi-dan-konflik.md) dan kendali antrean [012](012-bte-kendali-dan-jadwal.md) juga bisa berjalan sendiri.
* Setelah [005](005-root-fondasi-desktop.md) dan [006](006-bte-reservasi-dan-konflik.md), worker [008](008-bdsm-worker-unduhan.md) dan [009](009-btfs-worker-file.md) bisa berjalan bersamaan. [007](007-bte-salin-lokal.md) hanya membutuhkan [006](006-bte-reservasi-dan-konflik.md). Hasil pertama ialah URL sampai file lokal [010](010-bdsm-unduhan-pertama.md) dan pilihan antarpanel sampai salinan terverifikasi [011](011-btfs-salin-antarpanel.md). Keduanya tidak saling menunggu.
* Setelah [007](007-bte-salin-lokal.md) dan [012](012-bte-kendali-dan-jadwal.md), adapter server [015](015-bte-volume-dan-server-file.md) dan multipart [018](018-bte-multipart-dan-rekonsiliasi.md) bisa maju bersama. GCS [020](020-bte-transfer-gcs.md) diperlukan di BTFS sejak P0, sedangkan BDSM baru mengaktifkannya di [041](041-bdsm-tujuan-gcs.md). Transfer BTFS antara dua lokasi remote memakai staging lokal [025](025-bte-staging-lokal.md) dan [027](027-btfs-transfer-antarremote.md) pada P0.
* Kandidat [033](033-bdsm-rilis-macos-bdsm.md) dan [034](034-btfs-rilis-macos-btfs.md) dibuktikan terpisah. [035](035-root-isolasi-lintas-aplikasi.md) hanya membutuhkan dua kandidat yang dapat dipasang untuk pengujian. Promosi BTE memerlukan bukti kedua konsumen. Tidak ada kewajiban memasang atau merilis kedua produk bersama.

## At a glance

Nomor ialah urutan yang disarankan. Kolom prasyarat menunjukkan ketergantungan wajib. Untuk adapter cukup bukti layanan yang disebut di detail. Untuk 035, tanda † berarti cukup ada kandidat yang bisa dipasang dari fitur pertama pada kedua scope. 015 dan 016 sedang berjalan. 018 memiliki adapter lokal untuk integrasi. Tahap lanjutan tidak menghambat rilis P0 macOS.

| No. | Nama scope dan tautan | Pemilik | Fase | Prioritas | Platform | Prasyarat | Bobot | Status | Fitur selesai/total | Langkah berikut |
|---|---|---|---|---|---|---|---|---|---|---|
| 001 | [Kelayakan macOS](001-root-kelayakan-macos.md) | root | Fondasi | P0 | macOS Apple Silicon | Tidak ada | M | done | 2/2 | [Bukti](001-root-kelayakan-macos/final-report.md) |
| 002 | [Standar workspace](002-root-standar-workspace.md) | root | Fondasi | P0 | macOS Apple Silicon | [001](001-root-kelayakan-macos.md) | S | done | 1/1 | [Bukti](002-root-standar-workspace/final-report.md) |
| 003 | [Kontrak transfer](003-bte-kontrak-transfer.md) | bte | Fondasi | P0 | macOS Apple Silicon | [002](002-root-standar-workspace.md) | M | done | 3/3 | [Bukti](003-bte-kontrak-transfer/final-report.md) |
| 004 | [Pencatatan pekerjaan](004-bte-pencatatan-pekerjaan.md) | bte | Fondasi | P0 | macOS Apple Silicon | [003](003-bte-kontrak-transfer.md) | L | done | 3/3 | [Bukti](004-bte-pencatatan-pekerjaan/final-report.md) |
| 005 | [Fondasi desktop](005-root-fondasi-desktop.md) | root | Fondasi | P0 | macOS Apple Silicon | [002](002-root-standar-workspace.md) | M | done | 2/2 | [Bukti](005-root-fondasi-desktop/final-report.md) |
| 006 | [Reservasi dan konflik](006-bte-reservasi-dan-konflik.md) | bte | Fondasi | P0 | macOS Apple Silicon | [004](004-bte-pencatatan-pekerjaan.md) | L | done | 2/2 | [Bukti](006-bte-reservasi-dan-konflik/final-report.md) |
| 007 | [Salin lokal](007-bte-salin-lokal.md) | bte | Alur lokal | P0 | macOS Apple Silicon | [006](006-bte-reservasi-dan-konflik.md) | M | done | 2/2 | [Bukti](007-bte-salin-lokal/final-report.md) |
| 008 | [Worker unduhan](008-bdsm-worker-unduhan.md) | bdsm | Alur lokal | P0 | macOS Apple Silicon | [004](004-bte-pencatatan-pekerjaan.md), [005](005-root-fondasi-desktop.md), [006](006-bte-reservasi-dan-konflik.md) | M | done | 3/3 | [Bukti](008-bdsm-worker-unduhan/final-report.md) |
| 009 | [Worker file](009-btfs-worker-file.md) | btfs | Alur lokal | P0 | macOS Apple Silicon | [004](004-bte-pencatatan-pekerjaan.md), [005](005-root-fondasi-desktop.md), [006](006-bte-reservasi-dan-konflik.md) | M | done | 3/3 | [Bukti](009-btfs-worker-file/final-report.md) |
| 010 | [Unduhan pertama](010-bdsm-unduhan-pertama.md) | bdsm | Alur lokal | P0 | macOS Apple Silicon | [007](007-bte-salin-lokal.md), [008](008-bdsm-worker-unduhan.md) | M | done | 2/2 | [Bukti](010-bdsm-unduhan-pertama/final-report.md) |
| 011 | [Salin antarpanel](011-btfs-salin-antarpanel.md) | btfs | Alur lokal | P0 | macOS Apple Silicon | [007](007-bte-salin-lokal.md), [009](009-btfs-worker-file.md) | M | done | 2/2 | [Bukti](011-btfs-salin-antarpanel/final-report.md) |
| 012 | [Kendali dan jadwal](012-bte-kendali-dan-jadwal.md) | bte | Pemulihan | P0 | macOS Apple Silicon | [004](004-bte-pencatatan-pekerjaan.md) | L | done | 3/3 | [Bukti](012-bte-kendali-dan-jadwal/final-report.md) |
| 013 | [Segmen dan pemulihan](013-bdsm-segmen-dan-pemulihan.md) | bdsm | Pemulihan | P0 | macOS Apple Silicon | [010](010-bdsm-unduhan-pertama.md) | L | done | 3/3 | [Bukti](013-bdsm-segmen-dan-pemulihan/final-report.md) |
| 014 | [Izin dan koneksi](014-btfs-izin-dan-koneksi.md) | btfs | Akses | P0 | macOS Apple Silicon | [011](011-btfs-salin-antarpanel.md) | M | done | 2/2 | [Bukti](014-btfs-izin-dan-koneksi/final-report.md) |
| 015 | [Volume dan server file](015-bte-volume-dan-server-file.md) | bte | Akses | P0 | macOS Apple Silicon | [007](007-bte-salin-lokal.md), [012](012-bte-kendali-dan-jadwal.md) | L | in-progress | 0/3 | `/develop Volume eksternal dan NAS terpasang` |
| 016 | [Site dan akun](016-bdsm-site-dan-akun.md) | bdsm | Akses | P0 | macOS Apple Silicon | [013](013-bdsm-segmen-dan-pemulihan.md) | M | in-progress | 0/2 | [Kualifikasi Dropbox](016-bdsm-site-dan-akun.md#gate-pengembangan-lokal) |
| 017 | [Inventaris dan operasi file](017-btfs-inventaris-dan-operasi-file.md) | btfs | Akses | P0 | macOS Apple Silicon | [014](014-btfs-izin-dan-koneksi.md) | M | done | 2/2 | [Bukti](017-btfs-inventaris-dan-operasi-file/final-report.md) |
| 018 | [Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md) | bte | Akses | P0 | macOS Apple Silicon | [007](007-bte-salin-lokal.md), [012](012-bte-kendali-dan-jadwal.md) | L | in-progress | 0/2 | Kualifikasi AWS dan R2 |
| 019 | [Bantuan Chromium](019-bdsm-bantuan-chromium.md) | bdsm | Akses | P0 | macOS Apple Silicon | [013](013-bdsm-segmen-dan-pemulihan.md), [016](016-bdsm-site-dan-akun.md) | M | planned | 0/2 | `/architect Serah terima Chromium yang pasti` |
| 020 | [Transfer GCS](020-bte-transfer-gcs.md) | bte | Akses | P0 | macOS Apple Silicon | [007](007-bte-salin-lokal.md), [012](012-bte-kendali-dan-jadwal.md), [018](018-bte-multipart-dan-rekonsiliasi.md) | M | in-progress | 0/1 | Kualifikasi GCS resmi |
| 021 | [Profil tujuan](021-bdsm-profil-tujuan.md) | bdsm | Pengiriman | P0 | macOS Apple Silicon | [010](010-bdsm-unduhan-pertama.md), [015](015-bte-volume-dan-server-file.md), [018](018-bte-multipart-dan-rekonsiliasi.md) | M | planned | 0/2 | `/architect Tujuan berversi dan riwayat BDSM` |
| 022 | [Lokasi dan objek](022-btfs-lokasi-dan-objek.md) | btfs | Pengiriman | P0 | macOS Apple Silicon | [014](014-btfs-izin-dan-koneksi.md), [015](015-bte-volume-dan-server-file.md), [017](017-btfs-inventaris-dan-operasi-file.md), [018](018-bte-multipart-dan-rekonsiliasi.md), [020](020-bte-transfer-gcs.md) | L | in-progress | 0/2 | [Kualifikasi per lokasi](022-btfs-lokasi-dan-objek.md#gerbang-lokal) |
| 023 | [Keputusan sumber](023-bte-keputusan-sumber.md) | bte | Pengiriman | P0 | macOS Apple Silicon | [006](006-bte-reservasi-dan-konflik.md), [007](007-bte-salin-lokal.md), [012](012-bte-kendali-dan-jadwal.md), [015](015-bte-volume-dan-server-file.md), [018](018-bte-multipart-dan-rekonsiliasi.md) | L | in-progress | 0/2 | Kualifikasi layanan dan perangkat |
| 024 | [Antrean dan batas laju](024-bdsm-antrean-dan-batas-laju.md) | bdsm | Pengiriman | P0 | macOS Apple Silicon | [012](012-bte-kendali-dan-jadwal.md), [013](013-bdsm-segmen-dan-pemulihan.md) | M | done | 2/2 | [Bukti](024-bdsm-antrean-dan-batas-laju/final-report.md) |
| 025 | [Staging lokal](025-bte-staging-lokal.md) | bte | Pengiriman | P0 | macOS Apple Silicon | [015](015-bte-volume-dan-server-file.md), [018](018-bte-multipart-dan-rekonsiliasi.md), [020](020-bte-transfer-gcs.md) | L | done | 2/2 | [Bukti](025-bte-staging-lokal/final-report.md) |
| 026 | [Pengiriman per tujuan](026-bdsm-pengiriman-per-tujuan.md) | bdsm | Pengiriman | P0 | macOS Apple Silicon | [021](021-bdsm-profil-tujuan.md), [023](023-bte-keputusan-sumber.md), [024](024-bdsm-antrean-dan-batas-laju.md) | L | planned | 0/3 | `/architect Kirim manual dari hasil final` |
| 027 | [Transfer antarremote](027-btfs-transfer-antarremote.md) | btfs | Pengiriman | P0 | macOS Apple Silicon | [022](022-btfs-lokasi-dan-objek.md), [025](025-bte-staging-lokal.md) | M | planned | 0/2 | `/develop Simulasi SFTP menuju GCS` |
| 028 | [Otomasi berizin](028-bdsm-otomasi-berizin.md) | bdsm | Pengiriman | P0 | macOS Apple Silicon | [016](016-bdsm-site-dan-akun.md), [019](019-bdsm-bantuan-chromium.md), [026](026-bdsm-pengiriman-per-tujuan.md) | L | planned | 0/2 | `/architect Pratinjau aturan berurutan` |
| 029 | [Transfer per file](029-btfs-transfer-per-file.md) | btfs | Pengiriman | P0 | macOS Apple Silicon | [022](022-btfs-lokasi-dan-objek.md), [023](023-bte-keputusan-sumber.md) | L | in-progress | 0/2 | [Kualifikasi per file](029-btfs-transfer-per-file.md#gerbang-lokal) |
| 030 | [Jendela dan notifikasi](030-bdsm-jendela-dan-notifikasi.md) | bdsm | Desktop | P0 | macOS Apple Silicon | [019](019-bdsm-bantuan-chromium.md), [026](026-bdsm-pengiriman-per-tujuan.md), [028](028-bdsm-otomasi-berizin.md) | M | planned | 0/2 | `/architect Jendela ringkas BDSM` |
| 031 | [Antrean dan pemantauan](031-btfs-antrean-dan-pemantauan.md) | btfs | Desktop | P0 | macOS Apple Silicon | [012](012-bte-kendali-dan-jadwal.md), [027](027-btfs-transfer-antarremote.md), [029](029-btfs-transfer-per-file.md) | M | planned | 0/2 | `/develop Jadwal satu kali dan kendali BTFS` |
| 032 | [Profil dan perbandingan](032-btfs-profil-dan-perbandingan.md) | btfs | Desktop | P0 | macOS Apple Silicon | [017](017-btfs-inventaris-dan-operasi-file.md), [029](029-btfs-transfer-per-file.md) | M | planned | 0/2 | `/architect Profil transfer yang bisa ditinjau ulang` |
| 033 | [Rilis macOS BDSM](033-bdsm-rilis-macos-bdsm.md) | bdsm | Kandidat | P0 | macOS Apple Silicon | [008](008-bdsm-worker-unduhan.md), [013](013-bdsm-segmen-dan-pemulihan.md), [019](019-bdsm-bantuan-chromium.md), [021](021-bdsm-profil-tujuan.md), [024](024-bdsm-antrean-dan-batas-laju.md), [026](026-bdsm-pengiriman-per-tujuan.md), [028](028-bdsm-otomasi-berizin.md), [030](030-bdsm-jendela-dan-notifikasi.md) | L | planned | 0/4 | `/architect Distribusi mandiri BDSM` |
| 034 | [Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md) | btfs | Kandidat | P0 | macOS Apple Silicon | [009](009-btfs-worker-file.md), [022](022-btfs-lokasi-dan-objek.md), [027](027-btfs-transfer-antarremote.md), [029](029-btfs-transfer-per-file.md), [031](031-btfs-antrean-dan-pemantauan.md), [032](032-btfs-profil-dan-perbandingan.md) | L | planned | 0/4 | `/architect Distribusi mandiri BTFS` |
| 035 | [Isolasi lintas aplikasi](035-root-isolasi-lintas-aplikasi.md) | root | Validasi | P0 | macOS Apple Silicon | [033](033-bdsm-rilis-macos-bdsm.md)†, [034](034-btfs-rilis-macos-btfs.md)† | L | planned | 0/3 | `/develop Isolasi instalasi dua arah` |
| 036 | [Salin di server](036-bte-salin-di-server.md) | bte | Lanjutan | P1 | macOS Apple Silicon | [018](018-bte-multipart-dan-rekonsiliasi.md), [020](020-bte-transfer-gcs.md) | L | in-progress | 0/1 | [Kualifikasi AC5](036-bte-salin-di-server.md) |
| 037 | [Aliran antarremote](037-bte-aliran-antarremote.md) | bte | Lanjutan | P1 | macOS Apple Silicon | [025](025-bte-staging-lokal.md) | L | done | 1/1 | [Bukti](037-bte-aliran-antarremote/final-report.md) |
| 038 | [Adapter tambahan](038-bte-adapter-tambahan.md) | bte | Lanjutan | P1 | macOS Apple Silicon | [007](007-bte-salin-lokal.md), [012](012-bte-kendali-dan-jadwal.md), [018](018-bte-multipart-dan-rekonsiliasi.md) | L | in-progress | 0/2 | [Pengembangan lokal](038-bte-adapter-tambahan.md#kualifikasi-akhir) |
| 039 | [Site tambahan](039-bdsm-site-tambahan.md) | bdsm | Lanjutan | P1 | macOS Apple Silicon | [016](016-bdsm-site-dan-akun.md), [033](033-bdsm-rilis-macos-bdsm.md) | L | planned | 0/1 | `/architect Sumber MEGA, Google Drive dan OneDrive` |
| 040 | [Pilihan salin server](040-btfs-pilihan-salin-server.md) | btfs | Lanjutan | P1 | macOS Apple Silicon | [034](034-btfs-rilis-macos-btfs.md), [036](036-bte-salin-di-server.md) | M | planned | 0/1 | `/develop Pratinjau salin server BTFS` |
| 041 | [Tujuan GCS](041-bdsm-tujuan-gcs.md) | bdsm | Lanjutan | P1 | macOS Apple Silicon | [020](020-bte-transfer-gcs.md), [033](033-bdsm-rilis-macos-bdsm.md) | M | planned | 0/1 | `/develop Pengiriman hasil web ke GCS` |
| 042 | [Pilihan streaming](042-btfs-pilihan-streaming.md) | btfs | Lanjutan | P1 | macOS Apple Silicon | [034](034-btfs-rilis-macos-btfs.md), [037](037-bte-aliran-antarremote.md) | M | planned | 0/1 | `/develop Pratinjau streaming BTFS` |
| 043 | [Koneksi tambahan](043-btfs-koneksi-tambahan.md) | btfs | Lanjutan | P1 | macOS Apple Silicon | [034](034-btfs-rilis-macos-btfs.md), [038](038-bte-adapter-tambahan.md) | L | planned | 0/1 | `/develop Lokasi dan arah tambahan BTFS` |
| 044 | [Update satu arah](044-btfs-update-satu-arah.md) | btfs | Lanjutan | P1 | macOS Apple Silicon | [032](032-btfs-profil-dan-perbandingan.md), [034](034-btfs-rilis-macos-btfs.md) | M | planned | 0/1 | `/develop Update pilihan tanpa penghapusan` |
| 045 | [Mirror satu arah](045-btfs-mirror-satu-arah.md) | btfs | Lanjutan | P1 | macOS Apple Silicon | [044](044-btfs-update-satu-arah.md) | L | planned | 0/3 | `/architect Simulasi Mirror dan sumber terputus` |
| 046 | [Otomasi profil](046-btfs-otomasi-profil.md) | btfs | Lanjutan | P1 | macOS Apple Silicon | [031](031-btfs-antrean-dan-pemantauan.md), [032](032-btfs-profil-dan-perbandingan.md), [034](034-btfs-rilis-macos-btfs.md) | L | planned | 0/2 | `/architect Jadwal berulang dan ringkasan BTFS` |
| 047 | [Operasi massal](047-btfs-operasi-massal.md) | btfs | Lanjutan | P1 | macOS Apple Silicon | [022](022-btfs-lokasi-dan-objek.md), [034](034-btfs-rilis-macos-btfs.md) | L | planned | 0/2 | `/architect Metadata massal dan pemulihan versi` |
| 048 | [Browser tambahan](048-bdsm-browser-tambahan.md) | bdsm | Lanjutan | P1 | macOS Apple Silicon | [019](019-bdsm-bantuan-chromium.md), [033](033-bdsm-rilis-macos-bdsm.md) | M | planned | 0/2 | `/architect Jalur unduhan Firefox` |
| 049 | [Tujuan tambahan](049-bdsm-tujuan-tambahan.md) | bdsm | Lanjutan | P1 | macOS Apple Silicon | [033](033-bdsm-rilis-macos-bdsm.md), [038](038-bte-adapter-tambahan.md) | M | planned | 0/1 | `/develop Tujuan Drive, OneDrive, Dropbox, WebDAV dan SMB` |
| 050 | [Platform tambahan BDSM](050-bdsm-platform-tambahan-bdsm.md) | bdsm | Lanjutan | P1 | Linux, Windows | [033](033-bdsm-rilis-macos-bdsm.md) | L | planned | 0/2 | `/architect Kualifikasi BDSM pada Linux` |
| 051 | [Platform tambahan BTFS](051-btfs-platform-tambahan-btfs.md) | btfs | Lanjutan | P1 | Linux, Windows | [034](034-btfs-rilis-macos-btfs.md) | L | planned | 0/2 | `/architect Kualifikasi BTFS pada Linux` |
| 052 | [Eksekutor tanpa UI](052-bte-eksekutor-tanpa-ui.md) | bte | Lanjutan | P2 | macOS Apple Silicon | [004](004-bte-pencatatan-pekerjaan.md), [012](012-bte-kendali-dan-jadwal.md), [023](023-bte-keputusan-sumber.md) | L | done | 1/1 | [Bukti](052-bte-eksekutor-tanpa-ui/final-report.md) |
| 053 | [Adapter tahap akhir](053-bte-adapter-tahap-akhir.md) | bte | Lanjutan | P2 | macOS Apple Silicon | [007](007-bte-salin-lokal.md), [012](012-bte-kendali-dan-jadwal.md), [018](018-bte-multipart-dan-rekonsiliasi.md) | L | planned | 0/1 | `/architect Adapter SharePoint, MEGA, Swift dan Box` |
| 054 | [Transfer antarperangkat](054-bdsm-transfer-antarperangkat.md) | bdsm | Lanjutan | P2 | macOS Apple Silicon | [026](026-bdsm-pengiriman-per-tujuan.md), [033](033-bdsm-rilis-macos-bdsm.md) | L | planned | 0/1 | `/architect Pengiriman antarperangkat BDSM` |
| 055 | [Sinkronisasi dua arah](055-btfs-sinkronisasi-dua-arah.md) | btfs | Lanjutan | P2 | macOS Apple Silicon | [044](044-btfs-update-satu-arah.md) | L | planned | 0/1 | `/architect Acuan pasangan dan konflik dua arah` |
| 056 | [Pemantau folder](056-bdsm-pemantau-folder.md) | bdsm | Lanjutan | P2 | macOS Apple Silicon | [028](028-bdsm-otomasi-berizin.md), [033](033-bdsm-rilis-macos-bdsm.md) | M | planned | 0/1 | `/architect Pemantauan folder hasil BDSM` |
| 057 | [Layanan tahap akhir](057-btfs-layanan-tahap-akhir.md) | btfs | Lanjutan | P2 | macOS Apple Silicon | [034](034-btfs-rilis-macos-btfs.md), [053](053-bte-adapter-tahap-akhir.md) | L | planned | 0/1 | `/develop Aktivasi SharePoint, MEGA, OpenStack Swift dan Box` |
| 058 | [Transformasi dan buffer](058-bdsm-transformasi-dan-buffer.md) | bdsm | Lanjutan | P2 | macOS Apple Silicon | [026](026-bdsm-pengiriman-per-tujuan.md), [033](033-bdsm-rilis-macos-bdsm.md) | L | planned | 0/2 | `/architect Identitas hasil kompresi dan enkripsi` |
| 059 | [Agent jarak jauh](059-btfs-agent-jarak-jauh.md) | btfs | Lanjutan | P2 | macOS Apple Silicon | [034](034-btfs-rilis-macos-btfs.md), [052](052-bte-eksekutor-tanpa-ui.md) | L | planned | 0/2 | `/architect Akses mandiri agent BTFS` |
| 060 | [Tujuan Azure Blob](060-bdsm-tujuan-azure-blob.md) | bdsm | Lanjutan | P2 | macOS Apple Silicon | [033](033-bdsm-rilis-macos-bdsm.md), [038](038-bte-adapter-tambahan.md) | M | planned | 0/1 | `/develop Profil tujuan Azure Blob` |
| 061 | [CLI pengguna](061-btfs-cli-pengguna.md) | btfs | Lanjutan | P2 | macOS Apple Silicon | [034](034-btfs-rilis-macos-btfs.md), [045](045-btfs-mirror-satu-arah.md), [055](055-btfs-sinkronisasi-dua-arah.md), [059](059-btfs-agent-jarak-jauh.md) | M | planned | 0/1 | `/architect CLI BTFS dengan izin setara` |
| 062 | [Tujuan MEGA](062-bdsm-tujuan-mega.md) | bdsm | Lanjutan | P2 | macOS Apple Silicon | [033](033-bdsm-rilis-macos-bdsm.md), [053](053-bte-adapter-tahap-akhir.md) | M | planned | 0/1 | `/develop Profil tujuan MEGA` |

## Ringkasan pemilik

Setiap sel prioritas memuat jumlah file scope, lalu fitur selesai dibanding total fitur aktif. Indeks tidak dihitung sebagai file pekerjaan.

| Pemilik | P0 macOS | P1 | P2 | Total scope | Total fitur selesai/aktif |
|---|---|---|---|---|---|
| root | 4 · 5/8 | 0 · tidak ada fitur | 0 · tidak ada fitur | 4 | 5/8 |
| bte | 10 · 15/23 | 3 · 1/4 | 2 · 1/2 | 15 | 17/29 |
| bdsm | 11 · 10/27 | 5 · 0/7 | 5 · 0/6 | 21 | 10/40 |
| btfs | 10 · 9/23 | 8 · 0/13 | 4 · 0/5 | 22 | 9/41 |
| Total | 35 · 39/81 | 16 · 1/24 | 11 · 1/13 | 62 | 41/118 |

## Kesiapan rilis macOS

* **BDSM belum siap.** [033](033-bdsm-rilis-macos-bdsm.md) memerlukan 16 kebutuhan P0 BDSM, seluruh kontrak BTE P0 yang dipakai, AT01 sampai AT18 dan B01 sampai B05. Bukti tambahan mencakup keamanan akun Site, Chromium dan pengiriman berizin. Isolasi dua arah dibuktikan di [035](035-root-isolasi-lintas-aplikasi.md).
* **BTFS belum siap.** [034](034-btfs-rilis-macos-btfs.md) memerlukan 16 kebutuhan P0 BTFS, kontrak BTE P0 termasuk GCS, TF01 sampai TF19 dan B01 sampai B05. AWS, MinIO, R2 serta GCS perlu bukti terpisah. Bagian dua aplikasi pada TF01 dan TF13 dilengkapi di [035](035-root-isolasi-lintas-aplikasi.md).
* **Bukti bersama belum tersedia.** [035](035-root-isolasi-lintas-aplikasi.md) dapat dimulai saat kedua paket bisa dipasang. Hasilnya dipakai untuk dua keputusan rilis terpisah. Kegagalan kontrak bersama menahan promosi BTE. Kegagalan adapter yang terisolasi hanya menahan produk yang mewajibkannya. Perubahan BTE membutuhkan regresi kedua konsumen termasuk kombinasi dengan rilis sebelumnya bila ada.

Setiap paket membawa BTE, adapter, dependensi native dan worker Blood Lang sendiri. Desktop memakai Blood UI dalam Bahasa Indonesia. Satu penulis SQLite 3 lokal per aplikasi dan pengguna OS mengelola `bdsm.sqlite` atau `btfs.sqlite`. Kredensial Keychain, antrean, konfigurasi, direktori sementara dan distribusi terpisah. Reservasi file mengoordinasikan akses tanpa database bersama. BTE tidak bergantung pada UI atau kedua aplikasi.

**Bukti yang perlu direkam kelak** Gunakan akun uji, data sintetis dan checksum independen. Catat build rilis, Mac Apple Silicon 16 GB dengan SSD lokal, OS, toolchain, versi komponen dan provider, objek, byte ulang, hasil pemulihan, CPU, memori native dan RSS. Setiap aplikasi memiliki target 100.000 entri, file 100 GB dan 50 interupsi. Ambang spesifik tercantum di [033](033-bdsm-rilis-macos-bdsm.md) dan [034](034-btfs-rilis-macos-btfs.md). Ini target dari draf, belum ada hasil ukur.

| Uji | Pemilik dan tahap pembuktian | Bukti untuk rilis macOS |
|---|---|---|
| B01 | Desktop tiap produk, [uji dasar 005](005-root-fondasi-desktop/test-report.md) dan alur nyata [030](030-bdsm-jendela-dan-notifikasi.md) serta [031](031-btfs-antrean-dan-pemantauan.md) | [033](033-bdsm-rilis-macos-bdsm.md) dan [034](034-btfs-rilis-macos-btfs.md) membuktikan gulir 100.000 entri, progres, keyboard serta latar saat UI ditutup |
| B02 | Worker [008](008-bdsm-worker-unduhan.md) dengan [bukti lokal BDSM](008-bdsm-worker-unduhan/test-report.md) dan [009](009-btfs-worker-file.md) dengan [bukti lokal BTFS](009-btfs-worker-file/test-report.md) memakai BTE-010 dan BTE-019 dari [004](004-bte-pencatatan-pekerjaan.md) | [033](033-bdsm-rilis-macos-bdsm.md) dan [034](034-btfs-rilis-macos-btfs.md) menilai transaksi, WAL, migrasi, pemulihan paksa dan penghentian mutasi bila gagal |
| B03 | HTTP BDSM [013](013-bdsm-segmen-dan-pemulihan.md) dengan [bukti lokal](013-bdsm-segmen-dan-pemulihan/test-report.md), adapter FTPS dan SFTP BTE [015](015-bte-volume-dan-server-file.md), integrasi [021](021-bdsm-profil-tujuan.md) dan [022](022-btfs-lokasi-dan-objek.md) | [033](033-bdsm-rilis-macos-bdsm.md) dan [034](034-btfs-rilis-macos-btfs.md) membuktikan paralelisme, batal dan file di atas 4 GB tanpa callback menggantung |
| B04 | BTE [018](018-bte-multipart-dan-rekonsiliasi.md) bersama setiap produk di [021](021-bdsm-profil-tujuan.md) dan [022](022-btfs-lokasi-dan-objek.md) | [033](033-bdsm-rilis-macos-bdsm.md) memerlukan AWS serta minimal satu endpoint lain. [034](034-btfs-rilis-macos-btfs.md) memerlukan AWS, MinIO dan R2. Konflik, checksum, multipart dan respons hilang diuji per target |
| B05 | Distribusi BDSM [033](033-bdsm-rilis-macos-bdsm.md) dengan host Chromium [019](019-bdsm-bantuan-chromium.md), BTFS [034](034-btfs-rilis-macos-btfs.md) tanpa host itu | Mesin bersih, satu paket, rahasia, latar, pembaruan dan uninstall. [035](035-root-isolasi-lintas-aplikasi.md) memeriksa beda versi dan pelepasan dua arah |

## Keputusan terbuka

Belum ada keputusan yang menghalangi pengurutan. Rekomendasi berikut belum menjadi ketetapan teknis.

| Area | Dampak bila belum terbukti | Rekomendasi untuk ditinjau |
|---|---|---|
| Acuan Mac dan akses native [001](001-root-kelayakan-macos.md) | Versi minimum pengguna dan kelayakan distribusi belum pasti | Gunakan usulan macOS 15+ Apple Silicon sebagai acuan awal. Tinjau pembatalan, validasi host, FFI, lisensi dan paket. Backend belum dipilih. TLS dan kriptografi bawaan Blood tidak dipakai untuk produksi |
| Identitas dan akses [006](006-bte-reservasi-dan-konflik.md) [023](023-bte-keputusan-sumber.md) | Hak eksklusif dan format reservasi lintas versi menentukan keamanan hapus | Format 1 memakai penanda persisten dan kunci SQLite. Uji hak hapus di 023 dan dua paket di 035. Jika bukti kurang, tahan mutasi dan tawarkan Salin untuk revisi stabil |
| Site dan browser [016](016-bdsm-site-dan-akun.md) [019](019-bdsm-bantuan-chromium.md) | Hak resmi dan batas sesi memengaruhi resume | Validasi Dropbox dan Chromium sebagai sasaran P0. Tanpa kesinambungan, pertahankan parsial dan tawarkan bantuan atau mulai baru terpisah. Pilihan teknologi ekstensi masih usulan |
| Matriks dan biaya [021](021-bdsm-profil-tujuan.md) [022](022-btfs-lokasi-dan-objek.md) | Klaim kompatibilitas dan biaya baca balik berbeda per endpoint | Usulkan MinIO untuk pasangan AWS pada BDSM, R2 perlu uji BDSM tersendiri. Pertahankan seluruh target BTFS. Minta izin biaya sebelum baca balik |
| Kapasitas dan kinerja [027](027-btfs-transfer-antarremote.md) [031](031-btfs-antrean-dan-pemantauan.md) [033](033-bdsm-rilis-macos-bdsm.md) [034](034-btfs-rilis-macos-btfs.md) | Staging berlebih atau target tidak tercapai menahan paket terkait | Uji usulan satu staging aktif, margin awal 2 GB, dua transfer BTFS dan retensi riwayat selesai 90 hari yang dapat diubah. Perubahan sasaran memerlukan pengukuran dan persetujuan |
| Produksi dan Mirror [014](014-btfs-izin-dan-koneksi.md) [045](045-btfs-mirror-satu-arah.md) | Perubahan produksi atau daftar parsial dapat menghilangkan isi | Profil produksi lokal dimulai baca saja sesuai [0003](../specs/btfs/0003-izin-koneksi.md). Untuk Mirror P1, tinjau larangan mengosongkan tujuan, ambang 100 file sekaligus 5% dan konfirmasi tiap simulasi |
| Kepercayaan P2 [054](054-bdsm-transfer-antarperangkat.md) [058](058-bdsm-transformasi-dan-buffer.md) [059](059-btfs-agent-jarak-jauh.md) | Perpindahan akses, kunci dan pemilik eksekusi dapat mengubah jaminan P0 | Pertahankan batas hasil lokal final BDSM dan satu eksekutor BTFS hingga izin, pencabutan dan pemulihan terbukti |

## Keterlacakan

Sumber resmi ialah [BTE 1.0](../bte.md), [BDSM 1.1](../bdsm.md) dan [BTFS 1.0](../btfs.md). Rujukan lama dengan awalan `PRD-` dibaca sebagai nama huruf kecil ini. ID lama pada tabel migrasi BDSM tidak dihitung ulang.

**71 kebutuhan unik** terdiri dari 24 BTE, 19 BDSM dan 28 BTFS. Sebanyak 52 masuk P0, 13 masuk P1 dan 6 masuk P2. Jumlah sesuai acuan awal. Kolom ID utama menunjukkan satu pemilik per kebutuhan. Bila cakupannya terbagi, bukti di scope perluasan tetap diperlukan sesuai prioritas produk. Kontrak yang dipakai, perluasan dan pengujian tambahan tidak menambah jumlah ID.

### Pemilik kebutuhan

| Prioritas | ID utama | Scope utama | Bukti atau perluasan lain |
|---|---|---|---|
| P0 | BDSM-001, BDSM-015 | [008 Worker unduhan](008-bdsm-worker-unduhan.md) · [Bukti](008-bdsm-worker-unduhan/test-report.md) | [019](019-bdsm-bantuan-chromium.md) [033](033-bdsm-rilis-macos-bdsm.md) [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 | BDSM-003, BDSM-007 | [010 Unduhan pertama](010-bdsm-unduhan-pertama.md) · [Bukti](010-bdsm-unduhan-pertama/test-report.md) | [013](013-bdsm-segmen-dan-pemulihan.md) [016](016-bdsm-site-dan-akun.md) [019](019-bdsm-bantuan-chromium.md) [028](028-bdsm-otomasi-berizin.md) |
| P0 | BDSM-004, BDSM-005, BDSM-006 | [013 Segmen dan pemulihan](013-bdsm-segmen-dan-pemulihan.md) · [Bukti](013-bdsm-segmen-dan-pemulihan/test-report.md) | [016](016-bdsm-site-dan-akun.md) [019](019-bdsm-bantuan-chromium.md) [024](024-bdsm-antrean-dan-batas-laju.md) |
| P0 | BDSM-008 | [Bukti lokal](016-bdsm-site-dan-akun/development-report.md) · [016 Site dan akun](016-bdsm-site-dan-akun.md) | [028](028-bdsm-otomasi-berizin.md) |
| P0 | BDSM-009 | [019 Bantuan Chromium](019-bdsm-bantuan-chromium.md) | Di scope utama |
| P0 | BDSM-010 | [021 Profil tujuan](021-bdsm-profil-tujuan.md) | [026](026-bdsm-pengiriman-per-tujuan.md) |
| P0 | BDSM-014 | [024 Antrean dan batas laju](024-bdsm-antrean-dan-batas-laju.md) · [Bukti](024-bdsm-antrean-dan-batas-laju/test-report.md) | [026](026-bdsm-pengiriman-per-tujuan.md) |
| P0 | BDSM-011, BDSM-012 | [026 Pengiriman per tujuan](026-bdsm-pengiriman-per-tujuan.md) | [028](028-bdsm-otomasi-berizin.md) [030](030-bdsm-jendela-dan-notifikasi.md) |
| P0 | BDSM-013 | [028 Otomasi berizin](028-bdsm-otomasi-berizin.md) | [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 | BDSM-002 | [030 Jendela dan notifikasi](030-bdsm-jendela-dan-notifikasi.md) | [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 | BDSM-016 | [033 Rilis macOS BDSM](033-bdsm-rilis-macos-bdsm.md) | [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 | BTE-001, BTE-002, BTE-003, BTE-004, BTE-006 | [003 Kontrak transfer](003-bte-kontrak-transfer.md) · [Bukti](003-bte-kontrak-transfer/test-report.md) | [007](007-bte-salin-lokal.md) [033](033-bdsm-rilis-macos-bdsm.md) [034](034-btfs-rilis-macos-btfs.md) [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 | BTE-005, BTE-008, BTE-009, BTE-010, BTE-019 | [004 Pencatatan pekerjaan](004-bte-pencatatan-pekerjaan.md) · [Bukti](004-bte-pencatatan-pekerjaan/test-report.md) | [008](008-bdsm-worker-unduhan.md) [009](009-btfs-worker-file.md) [033](033-bdsm-rilis-macos-bdsm.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 | BTE-012, BTE-017 | [006 Reservasi dan konflik](006-bte-reservasi-dan-konflik.md) · [Bukti](006-bte-reservasi-dan-konflik/test-report.md) | [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 | BTE-014, BTE-018 | [007 Salin lokal](007-bte-salin-lokal.md) · [Bukti](007-bte-salin-lokal/test-report.md) | [015](015-bte-volume-dan-server-file.md) [018](018-bte-multipart-dan-rekonsiliasi.md) [025](025-bte-staging-lokal.md) · [Bukti staging](025-bte-staging-lokal/test-report.md) |
| P0 | BTE-007, BTE-011, BTE-015 | [012 Kendali dan jadwal](012-bte-kendali-dan-jadwal.md) · [Bukti](012-bte-kendali-dan-jadwal/test-report.md) | [024](024-bdsm-antrean-dan-batas-laju.md) [031](031-btfs-antrean-dan-pemantauan.md) |
| P0 | BTE-013 | [018 Multipart dan rekonsiliasi](018-bte-multipart-dan-rekonsiliasi.md) | [021](021-bdsm-profil-tujuan.md) [022](022-btfs-lokasi-dan-objek.md) [026](026-bdsm-pengiriman-per-tujuan.md) [029](029-btfs-transfer-per-file.md) |
| P0 | BTE-020 | [020 Transfer GCS](020-bte-transfer-gcs.md) | [022](022-btfs-lokasi-dan-objek.md) [027](027-btfs-transfer-antarremote.md) [041](041-bdsm-tujuan-gcs.md) |
| P0 | BTE-016 | [023 Keputusan sumber](023-bte-keputusan-sumber.md) | [026](026-bdsm-pengiriman-per-tujuan.md) [029](029-btfs-transfer-per-file.md) |
| P0 | BTFS-001 | [009 Worker file](009-btfs-worker-file.md) · [Bukti](009-btfs-worker-file/test-report.md) | [034](034-btfs-rilis-macos-btfs.md) [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 | BTFS-002, BTFS-008 | [011 Salin antarpanel](011-btfs-salin-antarpanel.md) · [Bukti lokal](011-btfs-salin-antarpanel/test-report.md) | [022](022-btfs-lokasi-dan-objek.md) [027](027-btfs-transfer-antarremote.md) [029](029-btfs-transfer-per-file.md) |
| P0 | BTFS-003, BTFS-004 | [014 Izin dan koneksi](014-btfs-izin-dan-koneksi.md) · [Bukti](014-btfs-izin-dan-koneksi/test-report.md) | [017](017-btfs-inventaris-dan-operasi-file.md) [022](022-btfs-lokasi-dan-objek.md) |
| P0 | BTFS-005 | [017 Inventaris dan operasi file](017-btfs-inventaris-dan-operasi-file.md) · [Bukti lokal](017-btfs-inventaris-dan-operasi-file/test-report.md) | [029](029-btfs-transfer-per-file.md) |
| P0 | BTFS-006, BTFS-013 | [022 Lokasi dan objek](022-btfs-lokasi-dan-objek.md) | [027](027-btfs-transfer-antarremote.md) [029](029-btfs-transfer-per-file.md) |
| P0 | BTFS-009 | [027 Transfer antarremote](027-btfs-transfer-antarremote.md) | [031](031-btfs-antrean-dan-pemantauan.md) |
| P0 | BTFS-007, BTFS-011 | [029 Transfer per file](029-btfs-transfer-per-file.md) · [Bukti lokal](029-btfs-transfer-per-file/test-report.md) | [031](031-btfs-antrean-dan-pemantauan.md) [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 | BTFS-010, BTFS-015 | [031 Antrean dan pemantauan](031-btfs-antrean-dan-pemantauan.md) | [034](034-btfs-rilis-macos-btfs.md) |
| P0 | BTFS-012, BTFS-014 | [032 Profil dan perbandingan](032-btfs-profil-dan-perbandingan.md) | [034](034-btfs-rilis-macos-btfs.md) |
| P0 | BTFS-016 | [034 Rilis macOS BTFS](034-btfs-rilis-macos-btfs.md) | [035](035-root-isolasi-lintas-aplikasi.md) |
| P1 | BDSM-018 | [039 Site tambahan](039-bdsm-site-tambahan.md) | [041](041-bdsm-tujuan-gcs.md) [049](049-bdsm-tujuan-tambahan.md) |
| P1 | BDSM-017 | [048 Browser tambahan](048-bdsm-browser-tambahan.md) | [050](050-bdsm-platform-tambahan-bdsm.md) |
| P1 | BTE-021 | [036 Salin di server](036-bte-salin-di-server.md) | [040](040-btfs-pilihan-salin-server.md) |
| P1 | BTE-022 | [037 Aliran antarremote](037-bte-aliran-antarremote.md) · [Spec](../specs/bte/0015-aliran-antarremote.md) · [Kode](../../packages/bte/relay.blood) · [Uji](037-bte-aliran-antarremote/test-report.md) | [042](042-btfs-pilihan-streaming.md) |
| P1 | BTE-023 | [038 Adapter tambahan](038-bte-adapter-tambahan.md) | [043](043-btfs-koneksi-tambahan.md) [049](049-bdsm-tujuan-tambahan.md) [060](060-bdsm-tujuan-azure-blob.md) |
| P1 | BTFS-017 | [040 Pilihan salin server](040-btfs-pilihan-salin-server.md) | Di scope utama |
| P1 | BTFS-018 | [042 Pilihan streaming](042-btfs-pilihan-streaming.md) | Di scope utama |
| P1 | BTFS-022 | [043 Koneksi tambahan](043-btfs-koneksi-tambahan.md) | Di scope utama |
| P1 | BTFS-019 | [044 Update satu arah](044-btfs-update-satu-arah.md) | Di scope utama |
| P1 | BTFS-020 | [045 Mirror satu arah](045-btfs-mirror-satu-arah.md) | Di scope utama |
| P1 | BTFS-021 | [046 Otomasi profil](046-btfs-otomasi-profil.md) | Di scope utama |
| P1 | BTFS-023 | [047 Operasi massal](047-btfs-operasi-massal.md) | Di scope utama |
| P1 | BTFS-024 | [051 Platform tambahan BTFS](051-btfs-platform-tambahan-btfs.md) | Di scope utama |
| P2 | BDSM-019 | [054 Transfer antarperangkat](054-bdsm-transfer-antarperangkat.md) | [056](056-bdsm-pemantau-folder.md) [058](058-bdsm-transformasi-dan-buffer.md) [060](060-bdsm-tujuan-azure-blob.md) [062](062-bdsm-tujuan-mega.md) |
| P2 | BTE-024 | [052 Eksekutor tanpa UI](052-bte-eksekutor-tanpa-ui.md) | [053](053-bte-adapter-tahap-akhir.md) [057](057-btfs-layanan-tahap-akhir.md) [059](059-btfs-agent-jarak-jauh.md) [062](062-bdsm-tujuan-mega.md) |
| P2 | BTFS-025 | [055 Sinkronisasi dua arah](055-btfs-sinkronisasi-dua-arah.md) | Di scope utama |
| P2 | BTFS-028 | [057 Layanan tahap akhir](057-btfs-layanan-tahap-akhir.md) | Di scope utama |
| P2 | BTFS-027 | [059 Agent jarak jauh](059-btfs-agent-jarak-jauh.md) | Di scope utama |
| P2 | BTFS-026 | [061 CLI pengguna](061-btfs-cli-pengguna.md) | Di scope utama |

### Uji penerimaan produk

Tabel gerbang di atas melacak B01 sampai B05. Di bawah ini nomor menunjukkan alur yang menghasilkan bukti. Seluruh AT P0 dinilai ulang di [033](033-bdsm-rilis-macos-bdsm.md) dan TF P0 di [034](034-btfs-rilis-macos-btfs.md). Uji dua paket juga memakai [035](035-root-isolasi-lintas-aplikasi.md). Tidak ada hasil uji yang tersirat dari pemetaan ini.

| Fase | Uji | Scope bukti |
|---|---|---|
| P0 BDSM | AT01 | [030](030-bdsm-jendela-dan-notifikasi.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT02 | [010](010-bdsm-unduhan-pertama.md) [013](013-bdsm-segmen-dan-pemulihan.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT03 | [013](013-bdsm-segmen-dan-pemulihan.md) [024](024-bdsm-antrean-dan-batas-laju.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT04 | [010](010-bdsm-unduhan-pertama.md) [013](013-bdsm-segmen-dan-pemulihan.md) [016](016-bdsm-site-dan-akun.md) [028](028-bdsm-otomasi-berizin.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT05 | [010](010-bdsm-unduhan-pertama.md) [013](013-bdsm-segmen-dan-pemulihan.md) [016](016-bdsm-site-dan-akun.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT06 | [013](013-bdsm-segmen-dan-pemulihan.md) [016](016-bdsm-site-dan-akun.md) [019](019-bdsm-bantuan-chromium.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT07 | [019](019-bdsm-bantuan-chromium.md) [028](028-bdsm-otomasi-berizin.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT08 | [007](007-bte-salin-lokal.md) [015](015-bte-volume-dan-server-file.md) [021](021-bdsm-profil-tujuan.md) [026](026-bdsm-pengiriman-per-tujuan.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT09 | [023](023-bte-keputusan-sumber.md) [026](026-bdsm-pengiriman-per-tujuan.md) [030](030-bdsm-jendela-dan-notifikasi.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT10 | [018](018-bte-multipart-dan-rekonsiliasi.md) [021](021-bdsm-profil-tujuan.md) [026](026-bdsm-pengiriman-per-tujuan.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT11 | [006](006-bte-reservasi-dan-konflik.md) [010](010-bdsm-unduhan-pertama.md) [026](026-bdsm-pengiriman-per-tujuan.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT12 | [007](007-bte-salin-lokal.md) [023](023-bte-keputusan-sumber.md) [026](026-bdsm-pengiriman-per-tujuan.md) [030](030-bdsm-jendela-dan-notifikasi.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT13 | [015](015-bte-volume-dan-server-file.md) [023](023-bte-keputusan-sumber.md) [026](026-bdsm-pengiriman-per-tujuan.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT14 | [023](023-bte-keputusan-sumber.md) [026](026-bdsm-pengiriman-per-tujuan.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT15 | [012](012-bte-kendali-dan-jadwal.md) [013](013-bdsm-segmen-dan-pemulihan.md) [024](024-bdsm-antrean-dan-batas-laju.md) [028](028-bdsm-otomasi-berizin.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT16 | [008](008-bdsm-worker-unduhan.md) [010](010-bdsm-unduhan-pertama.md) [013](013-bdsm-segmen-dan-pemulihan.md) [021](021-bdsm-profil-tujuan.md) [024](024-bdsm-antrean-dan-batas-laju.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT17 | [008](008-bdsm-worker-unduhan.md) [012](012-bte-kendali-dan-jadwal.md) [013](013-bdsm-segmen-dan-pemulihan.md) [024](024-bdsm-antrean-dan-batas-laju.md) [030](030-bdsm-jendela-dan-notifikasi.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BDSM | AT18 | [008](008-bdsm-worker-unduhan.md) [016](016-bdsm-site-dan-akun.md) [019](019-bdsm-bantuan-chromium.md) [030](030-bdsm-jendela-dan-notifikasi.md) [033](033-bdsm-rilis-macos-bdsm.md) |
| P0 BTFS | TF01 | [003](003-bte-kontrak-transfer.md) [009](009-btfs-worker-file.md) · [Bukti](009-btfs-worker-file/test-report.md) [034](034-btfs-rilis-macos-btfs.md) [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 BTFS | TF02 | [011](011-btfs-salin-antarpanel.md) · [Bukti lokal](011-btfs-salin-antarpanel/test-report.md) [022](022-btfs-lokasi-dan-objek.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF03 | [014](014-btfs-izin-dan-koneksi.md) [017](017-btfs-inventaris-dan-operasi-file.md) · [Bukti lokal](017-btfs-inventaris-dan-operasi-file/test-report.md) [022](022-btfs-lokasi-dan-objek.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF04 | [014](014-btfs-izin-dan-koneksi.md) [017](017-btfs-inventaris-dan-operasi-file.md) · [Bukti lokal](017-btfs-inventaris-dan-operasi-file/test-report.md) [022](022-btfs-lokasi-dan-objek.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF05 | [011](011-btfs-salin-antarpanel.md) · [Bukti lokal](011-btfs-salin-antarpanel/test-report.md) [017](017-btfs-inventaris-dan-operasi-file.md) · [Bukti lokal](017-btfs-inventaris-dan-operasi-file/test-report.md) [022](022-btfs-lokasi-dan-objek.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF06 | [007](007-bte-salin-lokal.md) [015](015-bte-volume-dan-server-file.md) [018](018-bte-multipart-dan-rekonsiliasi.md) [020](020-bte-transfer-gcs.md) [022](022-btfs-lokasi-dan-objek.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF07 | [011](011-btfs-salin-antarpanel.md) · [Bukti lokal](011-btfs-salin-antarpanel/test-report.md) [017](017-btfs-inventaris-dan-operasi-file.md) · [Bukti lokal](017-btfs-inventaris-dan-operasi-file/test-report.md) [029](029-btfs-transfer-per-file.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF08 | [011](011-btfs-salin-antarpanel.md) · [Bukti lokal](011-btfs-salin-antarpanel/test-report.md) [025](025-bte-staging-lokal.md) · [Bukti staging](025-bte-staging-lokal/test-report.md) [027](027-btfs-transfer-antarremote.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF09 | [020](020-bte-transfer-gcs.md) [025](025-bte-staging-lokal.md) · [Bukti staging](025-bte-staging-lokal/test-report.md) [027](027-btfs-transfer-antarremote.md) [031](031-btfs-antrean-dan-pemantauan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF10 | [018](018-bte-multipart-dan-rekonsiliasi.md) [020](020-bte-transfer-gcs.md) [022](022-btfs-lokasi-dan-objek.md) [025](025-bte-staging-lokal.md) · [Bukti staging](025-bte-staging-lokal/test-report.md) [027](027-btfs-transfer-antarremote.md) [029](029-btfs-transfer-per-file.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF11 | [023](023-bte-keputusan-sumber.md) [029](029-btfs-transfer-per-file.md) [031](031-btfs-antrean-dan-pemantauan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF12 | [012](012-bte-kendali-dan-jadwal.md) [031](031-btfs-antrean-dan-pemantauan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF13 | [006](006-bte-reservasi-dan-konflik.md) [017](017-btfs-inventaris-dan-operasi-file.md) · [Bukti lokal](017-btfs-inventaris-dan-operasi-file/test-report.md) [023](023-bte-keputusan-sumber.md) [029](029-btfs-transfer-per-file.md) [034](034-btfs-rilis-macos-btfs.md) [035](035-root-isolasi-lintas-aplikasi.md) |
| P0 BTFS | TF14 | [014](014-btfs-izin-dan-koneksi.md) [032](032-btfs-profil-dan-perbandingan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF15 | [022](022-btfs-lokasi-dan-objek.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF16 | [032](032-btfs-profil-dan-perbandingan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF17 | [014](014-btfs-izin-dan-koneksi.md) [031](031-btfs-antrean-dan-pemantauan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF18 | [009](009-btfs-worker-file.md) · [Bukti](009-btfs-worker-file/test-report.md) [023](023-bte-keputusan-sumber.md) [025](025-bte-staging-lokal.md) · [Bukti staging](025-bte-staging-lokal/test-report.md) [027](027-btfs-transfer-antarremote.md) [029](029-btfs-transfer-per-file.md) [031](031-btfs-antrean-dan-pemantauan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P0 BTFS | TF19 | [031](031-btfs-antrean-dan-pemantauan.md) [034](034-btfs-rilis-macos-btfs.md) |
| P1 BTFS | TF20 | [044](044-btfs-update-satu-arah.md) |
| P1 BTFS | TF21 | [045](045-btfs-mirror-satu-arah.md) |
| P1 BTFS | TF22 | [045](045-btfs-mirror-satu-arah.md) |
| P1 BTFS | TF23 | [045](045-btfs-mirror-satu-arah.md) |
| P1 BTFS | TF24 | [046](046-btfs-otomasi-profil.md) |
| P2 BTFS | TF25 | [055](055-btfs-sinkronisasi-dua-arah.md) |
| P2 BTFS | TF26 | [061](061-btfs-cli-pengguna.md) |
| P2 BTFS | TF27 | [052](052-bte-eksekutor-tanpa-ui.md) · [Bukti lokal](052-bte-eksekutor-tanpa-ui/test-report.md) [059](059-btfs-agent-jarak-jauh.md) |

### Enam skenario utama

| Kondisi | Bukti penerimaan yang dicari | Jalur |
|---|---|---|
| Dropbox putus pada 78 dari 100 GB | Hanya 22 GB sisanya diambil setelah akun, revisi, representasi dan rentang sah. Jika berubah, simpan parsial tanpa transfer. Satu aturan berizin menghasilkan satu rencana | AT04, AT05 · [013](013-bdsm-segmen-dan-pemulihan.md) [016](016-bdsm-site-dan-akun.md) [028](028-bdsm-otomasi-berizin.md) |
| SFTP berhasil, S3 putus pada 72% | Tampil 1 dari 2. Sesudah restart hanya S3 dilanjutkan. Nol unduhan web baru atau kirim ulang SFTP. Sumber terlindungi sampai semua syarat sah | BTE-005, AT09, TF11 · [004](004-bte-pencatatan-pekerjaan.md) [023](023-bte-keputusan-sumber.md) [026](026-bdsm-pengiriman-per-tujuan.md) [029](029-btfs-transfer-per-file.md) |
| Respons akhir multipart hilang | Periksa objek dan versi sebelum retry. Adopsi sekali bila cocok. Bukti ambigu menahan retry serta hapus. Tidak ada versi tambahan | BTE-013, B04, AT10, TF10 · [018](018-bte-multipart-dan-rekonsiliasi.md) [026](026-bdsm-pengiriman-per-tujuan.md) [029](029-btfs-transfer-per-file.md) |
| BTFS hendak memindahkan file yang masih dibutuhkan BDSM | Tahan mutasi termasuk sesudah crash. Tawarkan tunggu atau salin revisi stabil. Setelah reservasi dilepas, periksa ulang | BTE-017, TF13 · [006](006-bte-reservasi-dan-konflik.md) [010](010-bdsm-unduhan-pertama.md) [029](029-btfs-transfer-per-file.md) [035](035-root-isolasi-lintas-aplikasi.md) |
| Sumber Mirror terputus | P1 saja. Sumber tidak dianggap kosong. Simulasi batal, tidak ada hapus baru, permintaan yang telah dikirim diperiksa dan dilaporkan | TF21, TF22, TF23 · [045](045-btfs-mirror-satu-arah.md) |
| Hanya satu aplikasi terpasang atau aplikasi lain dilepas | Uji kedua arah. Aplikasi tersisa dapat melanjutkan pekerjaan dengan konfigurasi, kredensial dan antrean sendiri. Hasil serta reservasinya aman | BTE-001, B05, TF01 · [033](033-bdsm-rilis-macos-bdsm.md) [034](034-btfs-rilis-macos-btfs.md) [035](035-root-isolasi-lintas-aplikasi.md) |

## Sesi berikutnya

1. Baca ulang PRD, batas scope, keadaan Git dan bukti aktual. Mulai sesi baru dari fitur aktif atau nomor terkecil yang memenuhi prasyarat. Satu scope siap jika semua bukti wajib tersedia dan tidak ada keputusan eksternal yang menghambat. Untuk adapter, bukti yang diminta terbatas pada layanan terkait. Nomor lain tidak menjadi syarat tersirat.
2. Ambil kotak kosong pertama di detail. `needs a decision` menandai keputusan yang bisa dibahas lewat `/architect` saat prasyarat tersedia. Ini tidak otomatis menghalangi pembahasan. `/audit` khusus standar setelah fondasi berjalan. `/develop` menjadi pintu masuk bila perilaku cukup jelas dari kontrak sebelumnya. Semua perintah di dokumen ini hanya rujukan.
3. Rekomendasi GA setelah pengembangan ialah `/check verify`, `/test`, lalu `/check review` dengan peninjau baru dan `/document`. Bukti uji dan hasil penerimaan menjadi dasar penutupan. Keputusan yang masih diasumsikan tetap dicatat sampai disahkan. Bobot relatif S, M dan L berarti kecil, sedang dan besar. Bobot tidak dipakai menghitung progres.
4. Pertahankan nomor, tautan, riwayat dan status yang didukung bukti. Perbarui bagian fitur, tabelnya, baris indeks, ringkasan dan matriks bersamaan. Cantumkan tautan spesifikasi, kode dan bukti setelah tersedia. Untuk pekerjaan baru, pakai nomor bebas berikutnya. Bila ketergantungan baru memerlukan perubahan urutan lama, laporkan konflik beserta usulan pemetaan sebelum mengubah nomor.
5. Hitung ulang per prioritas dan platform dari judul fitur unik. Pembilang hanya `done` atau `existing` dengan bukti seluruh hasil penerimaan. Penyebut mencakup semua fitur aktif termasuk `planned` dan `in-progress`. Keluarkan `dropped`, pertahankan riwayatnya dan hitung setiap fitur bersama satu kali. Persentase sama dengan pembilang dibagi penyebut dikali 100.

**Status dan kesiapan** `planned` berarti masih direncanakan. `in-progress` berarti sudah dirancang atau sedang dikerjakan. `existing` berarti sudah ada sebelum alur ini dan terbukti lengkap. `done` berarti selesai dengan bukti. `dropped` berarti dikeluarkan dari cakupan aktif. Kesiapan memulai dinilai terpisah dari status dan kesiapan rilis.

**Dasar pencatatan awal** Cabang `main` pada `fc23605` sejajar dengan `origin/main` lokal saat diperiksa. Hanya tiga PRD dan `.gitignore` yang terlacak. Tidak ada `AGENTS.md` yang berlaku, scope lama, spesifikasi, kode atau bukti pengujian. Pemeriksaan awal ini hanya memvalidasi dokumen.
