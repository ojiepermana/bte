# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)

**Scope**: 20 files, main vs origin/main (`b9749a8..b985c58`)

**Verdict**: Blocked

## Summary

Worker menyatukan penulisan SQLite dan menyimpan jeda sebelum membalas klien. Dua celah AC-4 memungkinkan antrean dibuka kembali tanpa bukti hasil eksternal yang sah atau hak yang sesuai dengan berkas kerja. Tenggat peluncuran, masa hidup jendela dan pembaruan akses saat gagal simpan juga perlu diperbaiki.

## Blockers

### 🔴 Bukti satu byte meloloskan publikasi yang belum dicocokkan, `apps/bdsm/recovery.c:158`

**Masalah** — Pemeriksaan menerima setiap bukti berisi sedikitnya satu byte dengan versi sama dengan niat dan versi pekerjaan yang sama atau lebih tinggi. Uji `tests/macos/worker.py:333` memasukkan `X'42'` dan mengharapkan mode siap. Tidak ada pemeriksaan yang menghubungkan bukti itu dengan operasi, tujuan, objek dan hasil aktual. Saat saya menjalankan kueri dari commit pada SQLite dalam memori dengan pekerjaan aktif versi 2, niat versi 1 dan bukti tersebut, keempat hitungan pelanggaran menghasilkan nol. Transaksi pemulihan mengubah pekerjaan menjadi antre versi 3, generasi 2.

**Dampak** — Sesudah proses mati di tengah publikasi, worker dapat mengantrekan lagi pekerjaan yang hasilnya masih meragukan. Ini melanggar AC-4 dan keputusan pada spesifikasi 0001 baris 73.

**Perbaikan** — Cocokkan hasil melalui pemeriksa yang mengenali jenis efek dan mengikat bukti ke tujuan, versi serta identitas hasil. Tahan mutasi saat pemeriksa belum tersedia atau bukti rusak. Uji bukti pendek, bukti untuk tujuan berbeda, serta satu bukti yang valid dari pemeriksa terisolasi.

### 🔴 Reservasi berkas lain memenuhi syarat pemulihan, `apps/bdsm/recovery.c:155`

**Masalah** — Syarat berkas kerja hanya meminta satu baris reservasi terkait unduhan. Di baris 107–132, worker membandingkan dua salinan hak berdasarkan pemilik, tanpa mengaitkan sumber daya dan hak eksklusif dengan identitas berkas yang diperiksa. Klaim baca 006 untuk berkas lain dapat konsisten di kedua basis data dan lolos selama kolom unduhan merujuk ke pekerjaan ini. Bahkan klaim baca atas parsial yang benar akan lolos.

**Dampak** — Worker dapat menyatakan pekerjaan siap meski hak eksklusif atas parsial dan slotnya hilang. AC-4 mensyaratkan pencocokan seluruh hak 006 sebelum mutasi.

**Perbaikan** — Gunakan identitas dan aturan jalur adapter 006 untuk memastikan hak yang dibutuhkan pekerjaan mencakup objek parsial, slot dan leluhurnya, lalu cocokkan tanda terima privat dengan registri. Tambahkan kasus klaim baca dan klaim berkas tetangga lewat `ReservationProbe`. Keduanya harus menahan mutasi dan mempertahankan marker asli.

## Major

### 🟠 Peluncuran selama pemulihan dapat melampaui tenggat lalu melewatkan pendaftaran jendela, `apps/bdsm/main.blood:18`

**Masalah** — Worker mulai mendengarkan sebelum `Mac.restore`, namun baru menerima pesan setelah seluruh berkas dibaca dan diperiksa (`apps/bdsm/recovery.c:57`). Klien mengirim `open` lalu menghentikan penantian setelah lima detik (`apps/bdsm/worker.c:225`). Membaca ulang berkas besar atau menunggu volume lambat dapat melampaui batas ini.

**Dampak** — Peluncuran kedua dapat menampilkan worker tidak tersedia. Worker kemudian dapat mencatat PID jendela yang masih hidup meski jendela gagal menerima jawaban dan menganggap dirinya belum terhubung. Saat jendela lain ditutup, hitungan jendela terakhir bisa salah.

**Perbaikan** — Sediakan balasan eksplisit selama pemulihan dan ulangi sambungan untuk pembacaan awal sampai siap. Daftarkan jendela pada tahap yang dapat dikonfirmasi. Uji dua peluncuran dengan pemulihan lebih lama dari lima detik dan periksa konfirmasi penutupan terakhir.

### 🟠 Jendela tertutup ketika satu pembacaan status terlambat, `apps/bdsm/window.blood:188`

**Masalah** — Kode 1 juga berarti tenggat baca habis atau sambungan gagal sementara (`apps/bdsm/worker.c:230`). Jendela langsung keluar dari loop jika satu permintaan status menghasilkan kode itu, sekalipun PID worker masih hidup.

**Dampak** — Operasi lambat dapat menutup UI terakhir tanpa konfirmasi dan membiarkan worker berjalan meski mode latar mati. Uji dua jendela saat ini memeriksa keluar global yang berhasil.

**Perbaikan** — Bedakan penghentian global dari koneksi terputus. Pertahankan jendela, tampilkan status dan sediakan penyambungan ulang bila hasil belum pasti. Uji satu respons status terlambat lalu respons berhasil dengan PID sama.

### 🟠 Pembaruan akses sementara mendahului commit, `apps/bdsm/access.m:119`

**Masalah** — Ketika Keychain tidak tersedia, `session[key]` langsung menyimpan login sebelum transaksi `connected()`. Jika transaksi gagal, worker membalas gagal dan menahan mutasi, tetapi `key_available()` tetap melihat sesi itu. Saat Keychain tersedia, pembaruan item lama juga mendahului commit. Uji pengganti API hanya mencakup operasi yang berhasil atau item awal yang belum ada.

**Dampak** — AC-5 dapat menghasilkan sesi hidup sesudah simpan gagal. Pembaruan Keychain yang berhasil diikuti kegagalan SQLite juga dapat membuat akun lama yang masih terhubung memakai nilai baru setelah restart.

**Perbaikan** — Publikasikan sesi sementara setelah commit. Untuk penyimpanan persisten, gunakan referensi baru dan aktifkan referensi bersama status akun dalam transaksi atau catat niat yang dapat dipulihkan. Paksa kegagalan SQLite saat menyimpan, periksa akses sesudah restart, dan uji pencabutan yang gagal dengan pengganti Security.

## Strengths

- Kunci sepanjang umur proses, pemeriksaan UID di kedua sisi dan penolakan pesan rusak sebelum mutasi mendukung AC-1.
- Pengujian SIGKILL di batas transaksi serta penolakan DDL SQLite memeriksa konsistensi progres dan riwayat secara langsung untuk AC-3. Penghapusan riwayat mempertahankan bukti, reservasi dan berkas pada kasus AC-5.

## Test coverage

Saya membaca perubahan 20 berkas, skenario AC-1 sampai AC-5 dan hasil verifikasi pengembang. Saya menjalankan ulang kueri rekonsiliasi serta transisi pekerjaan dari commit pada SQLite dalam memori. Pemeriksaan integritas menghasilkan `ok` dan pemeriksaan foreign key kosong pada contoh bukti satu byte. `git diff --check b9749a8 b985c58` lulus. Bukti eksekusi biner Blood, jendela AX dan penghentian paksa berasal dari laporan pengembang. Tinjauan ini tidak menjalankan ulang suite macOS, login OS atau Keychain pribadi.

# Review, main, 2026-12-28 · Siklus kedua

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)

**Scope**: 27 files, main vs origin/main (`b9749a8..27d7a94`)

**Verdict**: Blocked

## Summary

Kelima reproduksi awal sudah tertangani untuk niat eksternal, parsial, sambungan dua jendela dan akses yang gagal disimpan. Pemeriksaan hak atas parsial masih menyisakan satu jalur terpisah pada AC-4. Sesudah migrasi terputus, worker bisa mengantrekan pekerjaan yang sumbernya kehilangan perlindungan 006.

## Blockers

### 🔴 Pekerjaan aktif kembali ke antrean tanpa reservasi sumber, `apps/bdsm/recovery.c:163`

**Masalah** — Kueri pekerjaan hanya memeriksa versi profil dan pemilik yang terisi. `check_files(false)` memeriksa identitas dan isi artefak, sedangkan `check_rights()` di baris 94–95 mengembalikan sukses saat tabel reservasi kosong. Baris 175–176 kemudian menaikkan generasi dan versi serta mengantrekan pekerjaan aktif. Spesifikasi BDSM 0001 baris 66 dan 73 serta BTE 0003 mensyaratkan pencocokan hak sebelum pemulihan pekerjaan. Hak atas parsial saja juga belum membuktikan perlindungan sumber akhir.

**Bukti** — Saya membangun biner Blood dari 27d7a94 di direktori privat. Pada profil v1 saya memasukkan unduhan selesai tanpa parsial, artefak lokal sembilan byte dengan identitas dan SHA256 sesuai, rencana serta tujuan versi 1, satu pekerjaan aktif dengan UUID pemilik dan nol reservasi. Saya menghentikan proses dengan SIGKILL pada titik `commit` migrasi. Sebelum restart, `recovery.pending` ada dan pekerjaan masih `active` dengan versi dan generasi 1. Sesudah restart, `--status` mengembalikan `mode=ready`, marker menghilang, pekerjaan berubah menjadi `queued` dengan versi dan generasi 2, jumlah reservasi tetap nol dan `--background 1` berhasil. Pemeriksaan integritas lulus dan foreign key valid. Percobaan lain memakai hak eksklusif yang sah untuk parsial milik unduhan yang sama, dengan artefak sumber berbeda. Pekerjaan juga kembali ke antrean.

**Dampak** — Worker menyatakan pekerjaan layak dilanjutkan saat pemilik lain masih bebas memindahkan atau menghapus sumber. Ini melanggar AC-4 sebelum ada transfer nyata. Pengujian memperlihatkan perubahan antrean dan hilangnya penanda pemulihan. Pengujian ini tidak menjalankan efek pengiriman.

**Perbaikan** — Telusuri pekerjaan melalui rencana ke artefak, tuntut tanda terima privat lengkap yang melindungi objek, slot dan leluhur sumber sesuai 006, lalu cocokkan dengan registri. Tahan pekerjaan yang belum dapat dibuktikan sebelum pengambilalihan atau penghapusan marker. Tambahkan kasus migrasi dengan reservasi kosong dan reservasi yang hanya mencakup parsial. Periksa bahwa mutasi ditolak, marker bertahan dan keadaan pekerjaan tetap sama. Uji kelanjutan dengan tanda terima yang sesuai.

## Strengths

- BUG-001 dan BUG-002 tertangani untuk niat eksternal dan parsial. Uji mengikat objek dan slot dengan klaim riil adapter 006, serta menolak bukti publikasi yang belum dapat diverifikasi.
- BUG-003 dan BUG-004 membedakan pemulihan lambat, gangguan status dan keluar global. BUG-005 menerbitkan sesi sementara atau referensi baru setelah commit.

## Test coverage

Saya membaca 27 berkas perubahan dan menjalankan `git diff --check b9749a8 27d7a94`. Di profil sementara macOS arm64 saya membangun ulang worker dan menjalankan penguji UID, pengganti Keychain, `concurrent_launch`, `wrong_claim`, `external_effect`, `failed_upgrade`, `login`, `access` dan `slow_windows`. Semuanya lulus. Pengujian mencakup AC-1 hingga AC-5, termasuk dua jendela AX sesudah penghentian sementara. Uji `external_effect` menambahkan pekerjaan aktif bersamaan dengan niat publikasi sehingga pemeriksaan niat menghentikan pemulihan lebih awal. Kasus pekerjaan aktif tanpa niat dan tanpa hak sumber di atas memeriksa jalur yang terlewat itu. Bukti beban WAL, transaksi jeda dan suite regresi lengkap mengikuti laporan pengembang.

# Review, main, 2026-12-28 · Siklus ketiga

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)

**Scope**: 28 files, main vs origin/main (`b9749a8..09dc0bd`)

**Verdict**: Approve

## Summary

BUG-006 tertangani di `apps/bdsm/recovery.c:81` dan `apps/bdsm/rights.m:101`. Worker menelusuri setiap rencana ke artefak akhir dan memeriksa hak pemilik setiap pekerjaan yang belum selesai, termasuk pekerjaan yang dijeda. Pengambilalihan pekerjaan aktif dan penghapusan penanda migrasi baru terjadi setelah pencocokan hak dengan registri 006 berhasil. Seluruh reproduksi BUG-001 sampai BUG-006 lulus pada revisi ini.

## Strengths

- Kueri di `apps/bdsm/rights.m:63` membatasi tanda terima ke unduhan dan pemilik pekerjaan. Pemeriksaan mencakup objek, slot dan leluhur fisik dengan format yang sama seperti adapter Swift 006.
- Uji `tests/macos/worker.py:340` memeriksa keadaan, versi, generasi dan penanda sesudah penolakan maupun pemulihan. Adapter 006 memverifikasi ulang generasi reservasi sesudah pengambilalihan.

## Test coverage

Saya menjalankan `git diff --check b9749a8 09dc0bd` dan seluruh `python3 tests/macos/worker.py` pada salinan commit dalam direktori privat macOS arm64. Keduanya keluar 0. AC-1 dan AC-2 mencakup enam peluncuran, pesan rusak, dua jendela AX, pemulihan lambat, mode latar, login terisolasi dan jeda setelah restart. AC-3 mencakup 400 perubahan dengan WAL 1.048.576 byte dan SIGKILL di kedua sisi commit. AC-4 mencakup tiga titik penghentian migrasi, kedua variasi hak sumber, berkas berubah serta efek eksternal yang belum dapat dibuktikan. AC-5 mencakup sesi sementara, pengganti API Keychain, pratinjau dan penghapusan riwayat.

Saya juga menguji dua pekerjaan pada satu artefak setelah SIGKILL saat migrasi selesai commit. Pekerjaan aktif memiliki hak lengkap dan pekerjaan yang dijeda kehilangan tanda terima privatnya. Worker bertahan dalam mode `recovery`, menolak perubahan latar dan mempertahankan penanda serta kedua pekerjaan pada generasi dan versi 1. Setelah tanda terima pemilik kedua dipulihkan, worker beralih ke `ready`, pekerjaan aktif masuk antrean dengan generasi dan versi 2, pekerjaan kedua tetap dijeda pada generasi dan versi 1. Uji tambahan ini memakai profil sementara. Bukti login mencakup plist terisolasi dan eksekusi `--login` secara langsung. Login OS melalui paket terpasang termasuk scope 033.
