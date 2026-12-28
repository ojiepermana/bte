# 013 · Segmen HTTP dan pemulihan

Tiga fitur selesai pada macOS Apple Silicon. [Spesifikasi 0003](../../specs/bdsm/0003-segmen-http.md) mencakup BDSM-004, BDSM-005 dan BDSM-006. [Pengembangan](development-report.md), [review independen](review-report.md) dan [uji akhir](test-report.md) menutup AC-1 sampai AC-4.

## Cara memakai

1. Pilih Unduhan baru dan tinjau URL publik. Jika server memberikan rentang dengan ETag kuat, worker memakai bagian sampai 1 MiB. Untuk respons 200 baru, worker memakai satu aliran. Progres ditampilkan dalam byte.
2. Di Kelola, centang pekerjaan lalu pilih Jeda, Lanjutkan, Coba lagi, Dahulukan, Turunkan prioritas atau salah satu pilihan batal. Ringkasan menunjukkan jumlah yang diterapkan dan alasan setiap pilihan yang dilewati. Jeda membebaskan slot. Tanpa validator, bagian 200 yang terputus memerlukan unduhan baru.
3. Setelah restart masukkan URL asli untuk melanjutkan bagian yang tervalidasi. Setujui kembali HTTP tanpa enkripsi bila diperlukan. Jika revisi berubah, pertahankan bagian dan pilih Unduh ulang dengan nama baru. Untuk konflik publikasi, kosongkan nama tujuan lalu pilih Coba lagi. Worker memeriksa ulang bukti tanpa mengunduh lagi.

## Hasil dan batas

HTTP loopback membuktikan 4.294.967.313 byte dalam 4.097 permintaan dengan SHA256 yang cocok. Puncak empat koneksi pada uji akhir. Delapan per host dan 16 global diuji dengan 18 pekerjaan. SIGKILL menyisakan satu celah yang diambil kembali tanpa mengulang bagian sah. Pemeriksaan login tanpa tipe memakai awalan terbatas 4.096 byte. Pemeriksaan ini tidak menjamin pengenalan semua bentuk autentikasi. Disk penuh dan tidur disimulasikan. Uji penggantian folder memakai identitas direktori nyata.

Bukti lokal B03 hanya mencakup HTTP BDSM. Akun dan penyegaran URL oleh Site, bantuan browser, retry otomatis, jadwal serta otomasi masing-masing menunggu 016, 019, 024 dan 028. Rilis tetap memerlukan 033. Tidak ada perubahan pada BTE, BTFS, versi Blood atau dependensi. Untuk rollback, hentikan worker, simpan profil lengkap, registri dan bagian. Gunakan paket lama dengan salinan profil sebelum perubahan. Jangan melanjutkan parsial baru dari paket lama.

## Jejak pemeriksaan

Leader Astra 6.3 tetap aktif sesuai persetujuan. Semua pembantu memakai mode subagent. Architect Astra xhigh memetakan batas kode. Sol high memeriksa silang. Leader menulis spesifikasi, kode dan uji di sesi utama. Lima pemeriksaan Developer Astra high dan sepuluh investigasi Debugger Sol high tercatat dalam laporan pengembangan. Empat reviewer Sol high terpisah menilai diff sejak 1eb477d. Putusan akhir Approve pada 49060ed setelah tiga putaran perbaikan. Tester Sol medium memeriksa c12f71e. Identitas model dan effort diperiksa dari turn_context Codex.

Sumber akhir `0553454e1bbbe0f3d21135feb9c5fc7146b93cb3`. Sidik pemeriksaan sebelum penyelarasan status `29cea0fcdeb39711d342aa0fde8d393d5a46733e596d0248b871a0ba02dba800`. Tujuan pengiriman langsung origin/main tanpa PR, merge atau force push. Commit penutup mencakup laporan ini, status spesifikasi dan scope, indeks serta changelog. SHA penutup dapat diperiksa dengan `git log -1 --format=%H -- docs/scope/013-bdsm-segmen-dan-pemulihan/final-report.md`.

## Riwayat bte pada main

| Commit | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| d724274d083da8b150bc4a3fb16236a2c2dac79c | architect · design | docs(bdsm): tetapkan bukti rentang dan kendali unduhan | 013-bdsm-segmen-dan-pemulihan.md, 0003-segmen-http.md |
| 336b8e9036ce08bf6d2058ee291bccd874260fde | develop · http | feat(bdsm): validasi rentang paralel sebelum menulis dan memeriksa hasil | public.m, segments.inc, worker.c, BUG-001.md |
| 19f90b4095c26a314464b256fe62f6ec2cbd38ed | develop · http | feat(bdsm): pulihkan celah dan terapkan kendali per pilihan | controls.inc, main.blood, package.blood, panel.m, public.m, segments.inc, window.blood, worker.c, worker.h, BUG-002.md |
| c4ebb2a9ffb27f436b5f46f30330359ef77f17ea | develop · http | test(bdsm): buktikan pemulihan dan kendali HTTP di atas 4 GiB | BUG-003.md, download_ui.m, segments.py, worker_ui.m |
| 6a3fd5c0efde2a36ca4271398b376d2298cab556 | develop · http | fix(bdsm): tolak formulir login pada rentang lanjutan | segments.inc, BUG-004.md, segments.py |
| a1947d46d9c6edb08dd69c920f6c7c2614e3dde2 | develop · http | fix(bdsm): pertahankan pilihan saat hanya progres berubah | controls.inc, panel.m, public.m, segments.inc, BUG-005.md, segments.py |
| ade8aff5948467aa7d9e7b1b617c8a548969bfd3 | develop · http | docs(bdsm): catat bukti pengembangan dan pemeriksaan runtime | 013-bdsm-segmen-dan-pemulihan.md, development-report.md |
| cd4f05fc62b826ce7f420a0f240274769661f0fa | review · http | docs(review): catat empat kegagalan integrasi HTTP | review-report.md |
| 9fb50b3d0d2a22418d1b429684af8e809df88bc9 | develop · http | fix(bdsm): lepas slot saat jeda dan periksa ulang sebelum lanjut | controls.inc, public.m, worker.c, worker.h, BUG-006.md, segments.py |
| cc828a4fa1644e856b2fe616f9e80d24821daedc | develop · http | fix(bdsm): hentikan unduhan saat tujuan hilang sebelum membersihkan bagian | controls.inc, panel.m, public.m, window.blood, worker.c, BUG-007.md, segments.py |
| d496031498ee5a9c26333070c3c400e24a52ff70 | develop · http | fix(bdsm): bedakan dokumen login dari isi biner | segments.inc, BUG-008.md, segments.py |
| cb4df5415ef6c8d071c83ca75bb5784fe24fba56 | develop · http | test(bdsm): ukur ambang laju dan penarikan slot secara deterministik | controls.inc, public.m, rate.h, segments.inc, download_rate.c, segments.py |
| edea17696af0563eb71bcec12d0ffc5cec06f1c2 | develop · http | docs(bdsm): verifikasi ulang empat temuan review | development-report.md |
| 5b5b29302d6cc49488537fcc4819e22b62b62007 | review · http | docs(review): tutup empat temuan dan catat login berkomentar | review-report.md |
| f24432ff1b05a2da0bdc587e5be270a8efb9b43c | develop · http | fix(bdsm): periksa awalan HTML lintas callback HTTP | segments.inc, BUG-009.md, segments.py |
| ec7e08858e4e79bd9347f33df4141536b9d8b11f | develop · http | docs(bdsm): catat verifikasi respons HTML terpecah | development-report.md |
| a2395200830e1a39a05fe4cfedfeddb466f2e24b | review · http | docs(review): verifikasi login dan catat konflik publikasi | review-report.md |
| 0553454e1bbbe0f3d21135feb9c5fc7146b93cb3 | develop · http | fix(bdsm): izinkan publikasi ulang eksplisit setelah konflik nama | controls.inc, panel.m, public.m, segments.inc, BUG-010.md, segments.py |
| 49060ed858d88b59d3966ee39b78b075f005eac4 | develop · http | docs(bdsm): rekam hasil retry tanpa transfer ulang | development-report.md |
| c12f71ec0bcf34bc25a9504528a7e8e945e2a723 | review · http | docs(review): setujui pemulihan HTTP dan publikasi ulang | 013-bdsm-segmen-dan-pemulihan.md, review-report.md |
| 5eff1151b183c7115334a95a12d8bb23259b2657 | test · http | docs(test): catat pengujian akhir HTTP dan dua klon bersih | 013-bdsm-segmen-dan-pemulihan.md, test-report.md |
