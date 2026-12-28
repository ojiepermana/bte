# 009 · Worker file BTFS

Ketiga fitur BTFS-001 selesai pada macOS Apple Silicon untuk sisi worker lokal. [Spesifikasi 0001](../../specs/btfs/0001-worker-file.md), [verifikasi](development-report.md), [review independen](review-report.md) dan [uji penerimaan](test-report.md) mencakup AC-1 sampai AC-5. Revisi teknis `d737be64a7dc608a4a2b2f04974bd14d917d564561076867ae69efebc952d374`. Sumber b745db3 disetujui pada review kedua. Pengujian di 1d174a7 memakai kode yang sama.

## Penggunaan dan bukti

Jalankan `python3 tests/macos/file_worker.py` dari root pada sesi grafis. Jendela Blood UI, soket Unix, SQLite dan reservasi 006 berjalan nyata. Profil baru kosong. Runner memasukkan data sintetis saat proses mati di direktori sementara privat. Enam klien berbagi satu penulis. Setelah restart, transfer 7 tetap dijeda pada 18 byte versi 2. Hapus riwayat mempertahankan profil, staging, hasil dan bukti. Uji mencakup penghentian paksa sebelum dan sesudah commit serta tiga batas migrasi.

Profil pengguna berada di `~/Library/Application Support/org.blood.btfs`. Hanya worker membuka btfs.sqlite untuk menulis. [Protokol](../../../apps/btfs/worker.h) memakai versi 1. Login dan latar mati sampai pengguna mengaktifkannya. Setelah pergantian worker, gunakan Sambungkan ulang. Pratinjau menampilkan jumlah dan status tanpa isi lokasi.

## Temuan dan batas

[Login kedaluwarsa](bugs/BUG-001.md), [versi tujuan](bugs/BUG-002.md) dan [pergantian PID](bugs/BUG-003.md) sudah diperbaiki dan diuji ulang. Tiga variasi pemicu kemampuan dan hubungan akun diperiksa terpisah dari runner tetap. Pengujian UID asing dan Keychain memakai pengganti. LaunchAgent diuji dalam profil terisolasi tanpa login ulang ke macOS. Bukti B02, TF01 dan TF18 terbatas pada worker. Pilihan antarpanel menyusul di 011. Paket terpasang dan isolasi lintas produk diuji di 034 dan 035.

## Pemulihan

Bila bukti tidak cocok, worker menahan mutasi. Hentikan proses sebelum pemulihan manual. Pertahankan database, WAL, penanda, staging, bukti dan registri hak. Pulihkan cadangan konsisten bersama paket kompatibel, lalu verifikasi ulang hak, isi staging dan efek. Jangan menghapus penanda untuk memaksa antrean berjalan. Niat eksternal tetap tertahan sampai ada adapter yang bisa memeriksa hasilnya.

## Pelaksanaan dan commit

Astra memimpin, menulis desain, kode dan tes di thread utama. Semua pendamping memakai mode subagent. Architect Astra xhigh memeriksa batas dan Sol high memeriksa silang. Dua Developer Astra high memverifikasi integrasi. Debugger Sol high mereproduksi BUG-001 tanpa mengedit. Dua Reviewer Sol high memeriksa perubahan kumulatif. Tester Sol medium menjalankan uji akhir. Identitas gpt-6.3-astra dan gpt-6.2-sol diperiksa lewat turn_context Codex.

Repositori bte, cabang main, dasar ace4542. Pengiriman langsung ke origin/main tanpa PR atau merge. SHA dokumentasi penutup dapat dilihat lewat `git log -1 --format=%H -- docs/scope/009-btfs-worker-file/final-report.md`.

| Commit | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| c07236c01d9b7008cc23a900a4211d91c7381699 | architect · design | docs(btfs): tetapkan pemulihan sesi dan batas akses worker | 009-btfs-worker-file.md, 0001-worker-file.md |
| 71781d1e18d33e6b575445198f02d30e748dd0ff | develop · worker | feat(btfs): pulihkan sesi file dengan satu penulis per pengguna | access.m, main.blood, package.blood, recovery.c, rights.m, schema.h, store.c, window.blood, worker.c, worker.h, desktop.py, verify.py, check.py |
| ff73343e648b7375bb179633b939b66398baf6eb | develop · worker | fix(btfs): periksa izin dalam transaksi saat mengantrekan ulang | access.m, recovery.c, store.c, BUG-001.md |
| d7086552fdc30025ca88e38bc6e22978abc901af | develop · worker | test(btfs): buktikan pemulihan sesi dan kedaluwarsa izin | 009-btfs-worker-file.md, development-report.md, file_worker.py, file_worker_keychain.m, file_worker_migration.c, file_worker_peer.c, file_worker_ui.m |
| a54e0e751a91244532b95311813e88c3f8a0af56 | review · worker | docs(review): catat perubahan tujuan dan pergantian worker BTFS | review-report.md |
| b745db3963c4ad38868c1e4a60b966f05718bd49 | develop · worker | fix(btfs): ikat perubahan tujuan ke versi dan jendela ke PID | schema.h, worker.c, BUG-002.md, BUG-003.md, development-report.md, file_worker.py, file_worker_ui.m |
| 1d174a71e0da96b5fe25b91bea648b174146b4e7 | review · worker | docs(review): setujui perlindungan versi dan sesi BTFS | 009-btfs-worker-file.md, review-report.md |
| e439ee7fa7d75122beec68fb6aea5ff2a6a630b9 | test · worker | docs(test): catat penerimaan dan regresi worker file BTFS | 009-btfs-worker-file.md, test-report.md |
