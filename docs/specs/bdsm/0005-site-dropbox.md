# 0005. Site dan akun Dropbox

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Anda memilih akun dan file di Site Manager. Sesudah restart, worker hanya mengambil bagian yang kurang bila akun dan isi masih cocok.

## Context

[013](0003-segmen-http.md) mengikat unduhan publik pada URL dan validator. Izin Dropbox dapat berakhir sementara file masih sama. Nama, domain dan ukuran tidak membuktikan identitas. [016](../../scope/016-bdsm-site-dan-akun.md) mencakup sumber saja.

## Requirements

* AC-1. Tampilkan ikon, domain, jenis, status dan batas Site. Masuk lewat browser sistem dengan OAuth PKCE. Dua akun satu domain dapat memilih satu atau banyak file tanpa bertukar akses.
* AC-2. Sepuluh pekerjaan satu akun memerlukan satu autentikasi ulang dan sepuluh pemeriksaan file. Putus akun menghapus akses lokal, menawarkan pencabutan dan menahan pekerjaan sampai akun yang sama kembali. File tetap ada. Profil, log dan ekspor bebas rahasia (AT18).
* AC-3. Sesudah restart dengan 78.000.000.000 byte persisten dari 100.000.000.000, ambil tepat 22.000.000.000 byte. Cocokkan content hash Dropbox dan sidik lokal sebelum publikasi (bagian sumber AT04).
* AC-4. Perubahan akun, ID, revisi, ukuran, hash atau representasi menghentikan resume sebelum permintaan isi. Tolak respons rentang salah tanpa mengubah parsial. Tawarkan versi baru terpisah (AT05). Tanpa API atau izin, tunggu bantuan (AT06).

## Options considered

Tautan sementara cocok dengan pengunduh publik tetapi berubah ketika kedaluwarsa. API unduh memberi metadata tiap respons dengan tambahan kerja untuk validasi. SDK membawa pengelolaan sesi tetapi menambah dependensi dan jalur transfer kedua.

## Decision

Pakai API v2 resmi, libcurl sistem, Foundation, Security, CommonCrypto dan panel AppKit pada host Blood. Worker menjadi satu penulis. Pertahankan reservasi, kendali dan publikasi 013. BTE dan aplikasi saudara tidak berubah.

## Rationale

ID file dan revisi memungkinkan pemeriksaan ulang meski akses berubah. Pengunduhan langsung menghindari penyimpanan URL sementara dan memungkinkan pemeriksaan metadata sebelum penulisan.

## Feature design

**Data dan status**. Tambahkan skema 5. Ikat satu Site resmi pada mode Dropbox dan domain dropbox.com. Pisahkan akun berdasarkan ID provider unik dengan relasi wajib ke accounts.id. Alias dari pilihan pengguna hanya untuk tampilan. Ikat satu snapshot wajib per downloads.id ke akun melalui downloads.account. Simpan ID file, content hash, revision, size dan representation identity. Jangan ubah snapshot saat login. Pakai public_files untuk reservasi dan tujuan, segments untuk bukti. URL publik tetap memerlukan akun kosong.

Akun terputus → login → aktif → perlu login atau terputus. Satu operasi login atau refresh aktif per akun. Putus membatalkan pekerjaan jaringan, menggugurkan hasil lama, membersihkan memori dan Keychain serta memindahkan antrean terkait ke waiting. Pertahankan paused dan done. Laporkan kegagalan penghapusan atau pencabutan. Sambung kembali hanya jika ID cocok. Jangan izinkan perintah simpan generik melewati pemeriksaan. Catat perubahan status tanpa isi permintaan.

**Antarmuka**. Panel memakai IPC lokal worker untuk sambung, daftar, pilih, lanjut dan putus. Hanya proses pengguna profil. Validasi panjang pesan, kepemilikan akun dan versi sebelum mutasi. Pilihan berulang tidak boleh menimpa tujuan. Tampilkan kosong, sibuk, batal dan alasan menunggu.

| Tindakan | Masukan wajib | Asal hasil dan kesalahan |
|---|---|---|
| Sambung | Kunci aplikasi publik BDSM_DROPBOX_APP_KEY, alias, akun lama bila ada | GET /oauth2/authorize di browser sistem, S256 dan state acak sekali pakai, callback terdaftar di loopback. POST /oauth2/token dengan verifier, cocokkan account_id lewat POST /2/users/get_current_account. Tolak batal, waktu habis, state atau akun salah |
| Daftar | Akun aktif dan path atau cursor | POST /2/files/list_folder dan /continue. Nama, ID, rev, size, content_hash dari FileMetadata. Hanya file yang dapat diunduh. Pilihan folder membuka halaman berikutnya |
| Ambil | Akun, ID dan tujuan lokal | POST /2/files/get_metadata berdasarkan ID sebelum lanjut. POST /2/files/download memakai ID dan Range untuk celah. Periksa Dropbox-API-Result terhadap snapshot. Tolak konflik dan 401 sampai izin sah |
| Putus | ID akun dan pilihan cabut | POST /2/auth/token/revoke bila dipilih. Kegagalan layanan tidak membatalkan putus lokal |

**Izin**. Daftarkan aplikasi native dengan callback http://127.0.0.1:53682/callback dan akses account_info.read, files.metadata.read, files.content.read. Bind hanya selama login, tolak port sibuk. Minta offline untuk refresh. Hanya refresh token melalui referensi Keychain atau sesi sementara bila penyimpanan gagal. Simpan token akses di memori. Kirim bearer hanya ke host resmi HTTPS yang ditetapkan, tanpa pengalihan. Jangan catat kode, token, cookie, URL privat atau respons mentah. Pisahkan transport uji dari profil normal. Site bantuan hanya membuka halaman sumber yang dipilih pengguna dan menunggu bukti resmi.

**Sumber nilai**. Katalog host memberi ikon folder sistem, mode, domain dan batas delapan koneksi per host. Status berasal dari sesi aktif atau alasan menunggu. Panel memilih folder lokal dan nama awal dari FileMetadata. Ikat pilihan pada akun dan metadata saat daftar ditampilkan. Periksa kembali sebelum byte pertama. Hanya berkas asli tanpa ekspor format. Gunakan expires_in dari token dan jam monoton. Naikkan generasi sesi tiap perubahan akses dan abaikan 401 lama. Satu pemberitahuan login per akun. Lakukan jaringan tanpa memblokir IPC. Untuk Site bantuan gunakan halaman HTTPS dari pengguna dan masukan tautan manual 013. Hanya URL publik dengan bukti 013 yang cocok dapat lanjut. Tawarkan salinan terpisah atau lanjut di browser jika berbeda. MFA dan browser tertutup diuji lengkap di 019.

**Validasi**. Setelah kedaluwarsa, perbarui dalam izin awal lalu periksa ulang per file. Batasi ukuran respons dan waktu. Pada 429 atau gangguan jaringan tahan untuk percobaan berikutnya. Sebelum menulis bagian, wajib 206, Content-Range persis, panjang sesuai, encoding identity dan metadata cocok. Periksa ulang bukti bagian lama dan hak 006. Untuk file kosong periksa metadata dan hash tanpa Range. Hitung SHA256 atas gabungan digest biner SHA256 tiap blok 4 MiB berurutan, termasuk blok terakhir yang pendek. Cocokkan dengan hash resmi. Pertahankan juga SHA256 lokal. Jangan publikasikan hasil meragukan.

**Pengujian**. Buktikan pilihan dan pemulihan dengan dua akun sintetis Dropbox terisolasi serta objek 100 GB (AC-1, AC-3). Hitung juga probe dalam celah yang disimpan, tanpa tumpang tindih. Catat rentang dan checksum independen. Uji putus saat aktif, identitas salah dan sepuluh pekerjaan (AC-2). Ganti revisi tanpa mengubah ukuran dan injeksikan respons salah pada server uji lokal (AC-4). Bedakan hasil lokal dari layanan resmi.

## Build plan

1. Migrasikan profil dan buktikan satu pilihan sampai hasil lokal dengan pemeriksaan hash (AC-1, AC-3).
2. Perluas panel ke banyak file, dua akun, pembaruan bersama dan putus (AC-1, AC-2).
3. Uji restart, hitung byte, tolak pergantian identitas serta periksa profil dan log (AC-2, AC-3, AC-4).

## Migration plan

Cadangkan versi 4 dan validasi katalog sebelum migrasi transaksional. Jangan kaitkan akun lama berdasarkan alias. Hentikan mutasi bila migrasi gagal. Untuk kembali, hentikan worker dan pisahkan profil baru beserta parsial dan registri. Pulihkan salinan lama yang konsisten.

## Gate lokal dan kualifikasi

Skema 5 melengkapi antrean 024. Setiap unduhan Site memakai http_queue dan batas koneksi host. Build biasa menolak akses resmi walaupun kunci aplikasi tersedia. Hanya build terpisah dengan definisi kompilasi `BDSM_DROPBOX_QUALIFICATION` boleh digunakan untuk kualifikasi dalam lingkungan uji resmi. Profil BDSM_TEST_ROOT tetap terbatas pada loopback. Lihat [pemisahan per AC](../../scope/016-bdsm-site-dan-akun.md#gate-pengembangan-lokal).

## Consequences

Penyedia harus mendaftarkan callback dan menyediakan akun uji. Pemeriksaan metadata menambah permintaan dan verifikasi akhir membaca seluruh file.

## Follow-up

Serah terima Chromium milik 019. Satu rencana berizin untuk AT04 lengkap milik 028. Hak tulis Dropbox tetap P1.
