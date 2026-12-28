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
