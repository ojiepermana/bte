# Tinjauan, main, 2026-12-28

**Peninjau**: gpt-6.2-sol (penulis gpt-6.3-astra)

**Cakupan**: 22 berkas, main terhadap origin/main, `ace4542e85cb59f0fd7ec6066544fedd25dde1b4..d7086552fdc30025ca88e38bc6e22978abc901af`

**Putusan**: Changes requested

## Ringkasan

Worker BTFS menyatukan akses SQLite, IPC dan pemulihan sesi. Perbaikan BUG-001 menahan transfer yang izinnya kedaluwarsa saat login ulang. Dua masalah masih memengaruhi pekerjaan setelah restart dan perintah jendela saat penulis berganti.

## Major

### 🟠 Tujuan pekerjaan dapat berubah tanpa membatalkan versi yang disetujui, `apps/btfs/schema.h:38`

**Masalah** — Tabel `destinations` menerima perubahan `endpoint`, `mode` atau `credential_ref` dengan versi lama. Pemulihan pada `apps/btfs/recovery.c:167` hanya membandingkan `j.profile_version` dengan `d.version` dan memeriksa pemilik. Saya menjalankan skema commit di SQLite dalam memori dengan transfer, objek, rencana dan pekerjaan aktif versi tujuan 1. Setelah `UPDATE destinations SET endpoint='changed' WHERE id=1`, pemeriksaan versi pekerjaan dan tampilan `unauthorized` masing-masing menghasilkan nol pelanggaran. Integritas dan foreign key tetap valid.

**Dampak** — Dengan bukti sumber dan hak yang sah, rekonsiliasi baris 185 dapat mengantrekan pekerjaan lama untuk lokasi yang sudah berbeda. Ini melanggar pembekuan tujuan berversi pada spesifikasi 0001 baris 47–49 dan AC-4.

**Perbaikan** — Ikat pekerjaan ke revisi tujuan yang tetap atau wajibkan kenaikan versi untuk perubahan yang memengaruhi tujuan dan akun. Tambahkan kasus pada fixture `plan` yang menolak perubahan endpoint dengan versi sama dan menahan pengambilalihan saat versi tujuan berubah.

### 🟠 Perintah jendela lama mencapai worker pengganti sebelum pemeriksaan PID, `apps/btfs/worker.c:253`

**Masalah** — `exchange` mengirim perintah sebelum membandingkan PID pada baris 284. Bila worker A mati paksa, berkas kunci tidak menyimpan tanda keluar A. Jika peluncuran lain memulai B sebelum tick berikutnya, jendela A masih dapat mengirim perintah ke B. Fungsi `btfs_reply` menjalankan perubahan pada baris 425 atau keluar global pada baris 436–446 sebelum jendela mengenali PID baru.

**Dampak** — Tombol keluar dari jendela lama dapat menghentikan sesi baru yang belum pernah didaftarinya. Perintah jeda juga bisa tersimpan meski UI melaporkan gagal tersambung. Ini mengganggu siklus dua jendela dan restart AC-2.

**Perbaikan** — Cocokkan identitas proses di soket yang baru terhubung dengan PID jendela sebelum mengirim perintah selain pembukaan ulang. Bila berbeda, minta jendela tersambung ulang. Uji jendela yang ditahan saat A mati paksa lalu B siap, kirim perintah lama dan pastikan B serta antreannya tetap utuh.

## Kekuatan

- Pemeriksaan login dan lanjut berlangsung di dalam transaksi perubahan antrean. Skenario `login_expiry` menguji versi, alasan, jeda manual dan isolasi akun untuk BUG-001.
- Pengujian migrasi menghentikan proses pada tiga batas dan memakai hak dari adapter 006 untuk memeriksa pemulihan staging serta sumber.

## Cakupan pengujian

Saya meninjau seluruh diff dan skenario AC-1 hingga AC-5. `git diff --check ace4542...d708655` lulus. Saya menjalankan pemeriksaan skema dan kueri versi tujuan di SQLite dalam memori. Bukti eksekusi Blood, SIGKILL, macOS dan jendela AX berasal dari laporan pengembang. `slow_windows` menahan lalu melanjutkan PID yang sama. Kasus pergantian PID setelah proses mati dan perubahan tujuan tanpa kenaikan versi belum tercakup.

# Tinjauan ulang, main, 2026-12-28

**Peninjau** — GPT-6 independen (penulis gpt-6.3-astra)

**Cakupan** — 25 berkas, main terhadap origin/main, `ace4542e85cb59f0fd7ec6066544fedd25dde1b4...b745db3963c4ad38868c1e4a60b966f05718bd49`

**Putusan** — Approve with nits

## Ringkasan

BUG-002 dan BUG-003 selesai pada `b745db3`. Perubahan tujuan mensyaratkan kenaikan versi dan rekonsiliasi menahan pekerjaan dengan versi lama. Jendela membandingkan PID dari kernel pada sambungan yang sama sebelum mengirim perintah dan dapat mendaftar lagi ke worker pengganti. Tinjauan AC-1 sampai AC-5 menyisakan satu kekurangan kecil pada cakupan regresi.

## Minor

### 🟡 Uji perubahan kemampuan dan koneksi akun, `tests/macos/file_worker.py:447`

**Masalah** — Kasus `destination_version` mencakup endpoint, mode, referensi kredensial dan penurunan versi. Pemicu di `apps/btfs/schema.h:19`, baris 38 dan 43 juga melindungi perubahan kemampuan koneksi dan tujuan serta pengikatan akun ke koneksi asal. Runner belum menguji ketiga perubahan tersebut.

**Dampak** — Regresi di daftar kolom pemicu dapat meloloskan perubahan hak akses dengan versi lama meski kasus yang ada tetap lulus.

**Perbaikan** — Tambahkan perubahan kemampuan tanpa kenaikan versi dan pemindahan akun ke koneksi kedua pada fixture sesi dan tujuan. Pastikan SQLite menolaknya dan menerima kenaikan versi yang sah.

## Kekuatan

- Pemicu versi tujuan dan pemeriksaan sebelum pengambilalihan bekerja bersama. Uji memeriksa bahwa pekerjaan lama tetap aktif dengan generasi semula saat pemulihan tertahan.
- Uji jendela nyata menahan aksi keluar, mengganti proses, lalu memeriksa PID dan antrean setelah penyambungan ulang.

## Cakupan pengujian

Saya meninjau diff kumulatif dan menjalankan `git diff --check`, build Blood BTFS serta kasus `destination_version` dan `replacement` lewat runner macOS pada profil sementara privat. Semua lulus. Probe UID dan Keychain memakai pengganti pengujian. Dalam SQLite memori, skema menolak tujuh perubahan terlarang termasuk perubahan kemampuan dan koneksi akun serta menerima kenaikan versi tujuan ke 2. Bukti rangkaian lengkap AC-1 sampai AC-5 tercatat dalam laporan pengembangan.

## Tindak lanjut Leader

Bukti turn_context Codex mengidentifikasi kedua peninjau sebagai gpt-6.2-sol high. Putusan kedua diterima. Ketiga variasi tambahan sudah diuji peninjau dan diminta lagi dalam verifikasi penerimaan terpisah. Cakupan runner permanen untuk variasi tersebut tetap menjadi catatan kecil.
