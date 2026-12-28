# 024 · Antrean dan batas laju BDSM

Kedua fitur BDSM-014 selesai. P0 macOS mencapai 37/81. Worker mengatur tiga unduhan, dua pengiriman dan maksimal dua pengiriman per tujuan secara bawaan. [Pengaturan dan batas uji](../../../tests/macos/README.md#antrean-worker-bdsm-024) menjelaskan IPC, satuan laju, jadwal dan pemulihan akses.

* [Keputusan](../../specs/bdsm/0004-antrean.md) dan [pengembangan](development-report.md) mencakup AC-1 sampai AC-5. Leader Astra 6.3 menulis spesifikasi, kode dan uji. Subagent memeriksa kontrak, memvalidasi implementasi dan menyelidiki kegagalan. Perubahan baseline 017 terpisah di 0efd3f5.
* [Review independen](review-report.md) oleh tiga subagent Sol 6.2 high berakhir Approve pada ae1901e. Dua putaran perbaikan menutup semua temuan. Catatan masalah meliputi [login](bugs/BUG-001.md), [slot host](bugs/BUG-002.md), [isolasi uji](bugs/BUG-003.md) dan [debit file](bugs/BUG-004.md).
* [Pengujian akhir](test-report.md) pada 72d9f2a oleh tester Sol 6.2 medium dan Leader lulus. Metadata Codex mengonfirmasi model reviewer dan tester. Sidik gate terintegrasi sebelum sinkronisasi status adalah `ac1eed2f6a3393691ef5b75c64104ebb237b8828054a1c6817933fde4e6aefb4`. Hanya status, laporan, changelog dan indeks berubah sesudahnya.

## Batas dan pemulihan

HTTP lokal menggunakan biner worker nyata. Pengiriman, baca balik dan kondisi jaringan tujuan menggunakan pekerjaan sintetis dan jam terkontrol. Pengiriman ke layanan dan beban gabungan menunggu 026. Rilis 033 tetap terbuka. Kuota mengatur byte yang diterima callback dalam setiap detik monoton. Setelah restart, URL publik perlu diberikan ulang sesuai kontrak 013. Tidak ada rahasia URL dalam antrean.

Untuk mundur, hentikan worker. Pertahankan profil, file kerja, registri, cadangan skema 3 dan marker jika ada. Gunakan paket lama hanya dengan salinan profil lama yang konsisten. Jangan menimpa pekerjaan baru dengan cadangan lama.

## Publikasi dan riwayat

Repositori bte pada main, dasar e53a8320c049fb5cda575e46594c7eab89aa675e. Target publikasi langsung ke origin/main tanpa PR, merge atau force push. SHA penutup dapat dilihat dengan `git log -1 --format=%H -- docs/scope/024-bdsm-antrean-dan-batas-laju/final-report.md`.

| SHA | Tahap dan tugas | Subjek | Berkas |
|---|---|---|---|
| 9753641afdcd11d9d247e8219974ca40940c6713 | architect design | docs(bdsm): tetapkan kebijakan antrean, laju dan retry 024 | 024-bdsm-antrean-dan-batas-laju.md, 0004-antrean.md |
| 0efd3f5e1322ea1a36f8d36ad1c408d7e6e29224 | develop queue | test(macos): periksa sisi dependensi probe tanpa mengunci bobot | verify.py, verify_dependencies.py |
| 0616098b92b8d01217cd748174ecfacc5beedb32 | develop queue | feat(bdsm): atur antrean, kuota dua arah dan retry HTTP persisten | admission.inc, controls.inc, package.blood, public.m, queue.blood, queue.h, queue.m, schema.h, segments.inc, store.c, window.blood, worker.c, worker.h, download.py, segments.py, worker.py |
| 051c850efbc2739cf39093293553df1b7f4c5b13 | develop queue | test(bdsm): buktikan kuota, jadwal dan lima retry melalui worker | queue_tests.blood, README.md, queue024.m, queue024.py |
| 16404db2dfd1b748fcba94491015121577c1e3d6 | develop queue | fix(bdsm): kembalikan jatah retry saat menunggu akses | public.m, segments.inc, BUG-001.md, queue024.py |
| f524b148101dee486f35b893ec80af9e5b8c9756 | develop queue | docs(bdsm): catat verifikasi antrean dan regresi probe | 024-bdsm-antrean-dan-batas-laju.md, development-report.md |
| 9bb344c173fd905cf39e4e227fcaaea34e97cf83 | review queue | docs(review): catat dua hambatan retry paralel dan uji jadwal | review-report.md |
| a4bd3151ace3dcdc0d18deb702c26da822f5633b | develop queue | fix(bdsm): tunggu slot dan periksa jaringan saat retry dimulai | admission.inc, segments.inc, BUG-002.md, development-report.md, queue024.m, queue024.py |
| 2bf8e6fae4245a6a2f43fa0df83a606405b940ba | develop queue | fix(bdsm): ikat semua rentang retry ke satu debit akses | segments.inc, BUG-001.md, development-report.md, queue024.py |
| 595169cb4c065841d8e5a829e28f551965e1c229 | develop queue | test(bdsm): isolasi sinyal pelepasan koneksi per kasus | BUG-003.md, development-report.md, queue024.py |
| 053f3e3f5389c277883d6d6c6f889a6b389aaa67 | review queue | docs(review): catat reset kuota file saat lanjut | review-report.md |
| 4e72c95b48dcb66db3f9f3ba76b1514b2675eb79 | develop queue | fix(bdsm): pertahankan debit file saat aliran dibuka kembali | segments.inc, BUG-004.md, development-report.md, queue024.py |
| ae1901e06ab8563726f7a187a99e20b9a6c7a12f | develop queue | docs(bdsm): catat validasi ulang debit file | development-report.md |
| 72d9f2af08a28e8ba6c3b67bb8c9aee741acaa70 | review queue | docs(review): terima antrean setelah verifikasi dua siklus jeda | 024-bdsm-antrean-dan-batas-laju.md, review-report.md |
| a275594b8ce15106a3fe7023d3818f1c7ce988dc | test queue | docs(test): rekam hasil worker, dua klon dan regresi baseline | 024-bdsm-antrean-dan-batas-laju.md, test-report.md |
