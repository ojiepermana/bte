# 008 · Worker unduhan BDSM

Ketiga fitur selesai pada macOS Apple Silicon. [Spesifikasi 0001](../../specs/bdsm/0001-worker-unduhan.md), [verifikasi](development-report.md), [review independen](review-report.md) dan [uji akhir](test-report.md) mencakup BDSM-001 dan BDSM-015. Keenam temuan ditangani dalam dua putaran perbaikan. Review ketiga menyetujui 09dc0bd. Pengujian akhir di a9c6076 memakai sumber yang sama. Revisi teknis workflow adalah `00b711732ef3938d9a2db697b858e8b0fe5aa68e31eec4eda7844f86a2c9e882`.

## Penggunaan dan bukti

Jalankan `python3 tests/macos/worker.py` dari root pada sesi grafis. Runner membangun aplikasi dan membuat profil privat sementara. Profil baru kosong. Uji memasukkan pekerjaan sintetis dengan parsial lokal dan reservasi dari adapter 006. Enam klien berbagi satu PID. Dua jendela bertahan saat worker lambat. Tutup mengikuti pilihan latar. Keluar sepenuhnya menyimpan keadaan. Setelah restart, pekerjaan 7 tetap dijeda pada 18 byte versi 2.

Worker membuka `bdsm.sqlite` di direktori privat `~/Library/Application Support/org.blood.bdsm`. Protokol lokal dijelaskan di [worker.h](../../../apps/bdsm/worker.h). Mode latar dan mulai saat login dinonaktifkan secara bawaan. Pratinjau hanya menampilkan ringkasan. Hapus riwayat mempertahankan hasil, bagian kerja dan bukti. Uji penolakan UID asing dan API Keychain memakai pengganti. LaunchAgent dijalankan secara terisolasi tanpa login ulang ke OS. Jendela, proses, IPC, SQLite dan reservasi berjalan secara nyata.

## Pemulihan dan batas

Bila versi berbeda, pulihkan paket kompatibel. Hentikan worker sebelum pemulihan manual. Pertahankan basis data, WAL, cadangan v1, penanda, berkas kerja dan registri hak bersama. Untuk mundur, pulihkan salinan konsisten sesuai skema paket dan jalankan pencocokan ulang. Jangan menghapus penanda untuk membuka antrean. Tanpa pemeriksa eksternal, semua niat efek tetap tertahan. Penghentian saat pergantian referensi dapat meninggalkan item Keychain tidak aktif. Uji tidak membuktikan ketahanan saat daya listrik hilang.

Bukti ini terbatas pada sisi worker dari B02 dan AT16 sampai AT18. URL nyata menunggu 010, integrasi akun dan browser menunggu 016 dan 019. Login OS pada paket terpasang dan penerimaan rilis tetap di 033.

## Pelaksanaan dan riwayat

Leader Astra medium menulis spesifikasi dan tes serta menjalankan verifikasi. Seluruh pendamping berupa subagent. Architect Astra xhigh memeriksa batas, Sol high memeriksa silang spesifikasi. Tiga Developer Astra high mengerjakan implementasi terkoordinasi dan perbaikan. Tiga Reviewer Sol high memeriksa diff kumulatif. Tester Sol medium menjalankan perintah akhir. Model gpt-6.3-astra dan gpt-6.2-sol diperiksa lewat turn_context Codex. Setelah gate teknis, hanya status, dokumentasi dan laporan yang berubah.

Repositori bte, cabang main, pengiriman langsung ke origin/main tanpa PR atau merge. Untuk SHA penutupan gunakan `git log -1 --format=%H -- docs/scope/008-bdsm-worker-unduhan/final-report.md`.

| Commit | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| 04fdeff68d63cc102816ec81093caf436425ebbb | architect · design | docs(bdsm): tetapkan siklus worker dan syarat pemulihan | 008-bdsm-worker-unduhan.md, 0001-worker-unduhan.md |
| e1e2fe138a7da1b3cbe1a7dc3226b71883fd71fc | develop · worker | feat(bdsm): kelola worker tunggal dan pulihkan sesi unduhan | access.m, main.blood, package.blood, recovery.c, schema.h, store.c, window.blood, worker.c, worker.h, desktop.py, verify.py, check.py |
| b985c581776bf629746a0cd6236823decefc0b51 | develop · worker | test(bdsm): buktikan siklus worker dan pemulihan paksa | 008-bdsm-worker-unduhan.md, development-report.md, worker.py, worker_keychain.m, worker_migration.c, worker_peer.c, worker_ui.m |
| 151149a68d3813c30e20dacbeccdbad202a34b75 | review · worker | docs(review): catat lima hambatan pemulihan dan sesi | review-report.md |
| 27d7a9423b81937576911c58ffd668658421f19a | develop · worker | fix(bdsm): tahan pemulihan tanpa bukti dan lindungi sesi saat gagal | access.m, package.blood, recovery.c, rights.m, window.blood, worker.c, worker.h, BUG-001.md, BUG-002.md, BUG-003.md, BUG-004.md, BUG-005.md, development-report.md, worker.py, worker_keychain.m, worker_ui.m |
| c7a7d1d47d2b4c86367b48883480c77f3842b03b | review · worker | docs(review): catat pemulihan tanpa hak atas sumber akhir | review-report.md |
| 09dc0bd53d1b398d05e83d75ad68d9727450a309 | develop · worker | fix(bdsm): periksa hak setiap pekerjaan atas sumber akhir | recovery.c, rights.m, worker.h, BUG-006.md, development-report.md, worker.py |
| a9c6076f7b2d2b7d213c62a947b46251168a1287 | review · worker | docs(review): setujui pemulihan dan hak sumber worker BDSM | 008-bdsm-worker-unduhan.md, review-report.md |
| ca50117c7c82cededd61c945a9c3be243ed0034e | test · worker | docs(test): catat penerimaan dan regresi worker unduhan | 008-bdsm-worker-unduhan.md, test-report.md |
