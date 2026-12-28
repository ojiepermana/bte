# 011 · Salin antarpanel BTFS

Dua fitur selesai pada jalur lokal BTFS-002 dan BTFS-008. [Spesifikasi 0002](../../specs/btfs/0002-salin-antarpanel.md), [verifikasi pengembangan](development-report.md), [tiga tinjauan independen](review-report.md) dan [uji akhir](test-report.md) membuktikan AC-1 sampai AC-4. Kode dan uji yang disetujui berada pada 099f10c4af7fffc7ad87c16de91639d8c4912d5f. Eksekusi akhir memakai b62052e, dengan perubahan dokumentasi saja. Revisi teknis sebelum penyelarasan status adalah `98f18e14c34f498c2ea83857e9e35d10cce5af16688d6968726bd00650f4c977`.

## Penggunaan

Buka **Dua panel** di BTFS. Pilih folder pada setiap sisi, aktifkan satu file dan tekan **Salin**, ⌘K atau seret ke sisi lain. Tinjau arah dan lokasi, jumlah, nama, izin, metode, ruang serta syarat sebelum memilih **Setujui salinan**. Perubahan material meminta tinjauan ulang. Laci menampilkan 30 hasil terbaru. Tab dan pasangan favorit memulihkan navigasi tanpa memulai pekerjaan.

Worker menjaga hak baca sumber dan slot tujuan. Salinan 3072256 byte cocok dengan sumber dan SHA256 independen. Publikasi eksklusif menjaga nama yang direbut. Pengujian mencakup penutupan tab aktif, kedua arah, penggantian worker, perubahan revisi, nama 255 byte dan pengulangan token. Pemeriksaan tambahan memakai citra APFS peka kapitalisasi.

## Batas dan pemulihan

Satu file biasa dan satu tujuan pada volume lokal. Biaya lokal belum diketahui. Batas ruang rendah disimulasikan. Driver menguji kontrol jendela dan penerima seret dengan objek lokal. Durasi token lima menit diperiksa pada kode. Bukti TF02, TF05, TF07 dan TF08 terbatas pada bagian lokal. Akun remote, inventaris rekursif, staging dan banyak tujuan memerlukan scope lanjutan. Belum ada keputusan rilis.

Jika terjadi interupsi, periksa hasil, bagian tersembunyi dan reservasi sebelum tindakan berikutnya. Worker menahan hasil ambigu tanpa mengulang otomatis. Riwayat navigasi dibatasi 64 per tab dan dipangkas bila ruang kerja melebihi 60000 byte. Untuk kembali ke versi lama, hentikan worker, pertahankan database v3, WAL, registri, bagian dan hasil. Pulihkan cadangan profil yang konsisten dengan paket lama setelah memastikan tidak ada pekerjaan yang masih memerlukan hak. Jangan menurunkan nomor skema secara manual.

## Pelaksanaan dan commit

Leader Astra 6.3 menulis desain, kode, tes dan dokumentasi pada sesi utama. Semua pendamping berupa subagent. Architect Astra xhigh menelusuri integrasi dan Sol high memeriksa silang. Tiga Developer Astra high memverifikasi implementasi. Tujuh investigasi Debugger Sol high tercatat pada [BUG-001](bugs/BUG-001.md) sampai [BUG-007](bugs/BUG-007.md). Tiga Reviewer Sol high menilai diff dari 4c23baf. Putusan akhir Approve. Tester Sol medium menjalankan lima perintah, semuanya keluar 0. Identitas peran utama diperiksa dari turn_context Codex.

Repositori bte pada main. Pengiriman langsung ke origin/main tanpa PR, merge atau force push. Commit penutup dapat diperiksa melalui `git log -1 --format=%H -- docs/scope/011-btfs-salin-antarpanel/final-report.md`.

| Commit | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| efcbc629e384e820c9c66188002c16feddf2695b | architect · design | docs(btfs): tetapkan arah dan persetujuan salinan lokal | 011-btfs-salin-antarpanel.md, 0002-salin-antarpanel.md |
| c50bd3cb798e4d4e6cb0727dcf0ab93fdc1e972b | develop · panels | feat(btfs): simpan dua panel dan verifikasi salinan lokal di worker | copy.m, main.blood, package.blood, panels.h, panels.m, recovery.c, rights.m, schema.h, store.c, window.blood, worker.c, worker.h, BUG-001.md |
| 441e78f93fdf18d60c79337302652e6ef06cef55 | develop · panels | test(btfs): uji arah, konflik, pemulihan dan bukti salinan | BUG-002.md, file_worker.py, panels.py, panels_ui.m |
| 3db8712068272aac10eeb2946a46a79f80127d2a | develop · panels | fix(btfs): stabilkan posisi sebelum persetujuan dan uji tutup tab aktif | panels.m, worker.c, 011-btfs-salin-antarpanel.md, BUG-003.md, development-report.md, panels.py, panels_ui.m |
| a62d89ce7264361f893d6125a8d4d64c5762dd2d | review · panels | docs(review): catat konflik nama, gulir dan sesi worker | review-report.md |
| 0b29ec6938b3289aecc22d60ea8f1cadab45c855 | develop · panels | fix(btfs): periksa nama setara dan reservasi sebelum persetujuan | copy.m, panels.h, rights.m, BUG-004.md, panels.py |
| 7eaae05af0f192addac3bc604a9ad71c09be26aa | develop · panels | fix(btfs): simpan posisi sebelum pergantian panel dan batasi riwayat | panels.m, BUG-005.md, panels.py, panels_ui.m |
| d969be40320b0cd888814d6ecd37c03c76640a7c | develop · panels | fix(btfs): hentikan panel lama saat sesi worker berakhir | panels.m, window.blood, worker.c, BUG-006.md, development-report.md, panels.py, panels_ui.m |
| ff830f1361d5f2df50d44045df0c0e40517766fa | develop · panels | test(btfs): buktikan pergantian tab cepat dan pemulihan batas bingkai | development-report.md, panels.py, panels_ui.m |
| 0dba481d05d379d5eea10ecb70235c4408a59725 | review · panels | docs(review): terima perbaikan dan catat dua kasus batas | review-report.md |
| 099f10c4af7fffc7ad87c16de91639d8c4912d5f | develop · panels | fix(btfs): tahan nama terlalu panjang dan uji token sekali pakai | copy.m, BUG-007.md, development-report.md, panels.py |
| b62052e85e3c99daac89033c46cf340fa0e56f52 | review · panels | docs(review): setujui salinan lokal BTFS pada 099f10c | 011-btfs-salin-antarpanel.md, review-report.md |
| 47ce80b00d8ec0c967a09ea53ee32c86a990ed3b | test · panels | docs(test): catat bukti antarpanel dan regresi macOS | 011-btfs-salin-antarpanel.md, test-report.md |
