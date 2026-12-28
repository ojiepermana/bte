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
