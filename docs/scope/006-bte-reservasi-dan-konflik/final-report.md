# 006 · Reservasi dan konflik

Kedua fitur selesai. [Spesifikasi 0003](../../specs/bte/0003-reservasi-lokal.md) mencakup BTE-017 dan BTE-012. Lihat [pengembangan](development-report.md), [review independen](review-report.md) dan [uji penerimaan](test-report.md).

## Cara memakai kontrak

1. Worker tepercaya menyediakan direktori koordinasi lokal privat bersama untuk pengguna yang sama. Buat basis data sekali. Jika hilang, hentikan operasi dan rekonsiliasi. Setiap worker menyimpan bukti pekerjaan di jurnalnya sendiri.
2. Dalam transaksi Reservations, bentuk Claim untuk seluruh jalur yang terdampak. LocalPath memerlukan akar fisik absolut. Gunakan protect untuk objek, slot dan leluhur. Ambil hak baca atau eksklusif sebelum menerima pekerjaan. Untuk mutasi, periksa kembali revisi dan kendali pohon. Hak lokal saja tidak cukup untuk menghapus.
3. Publication.select memilih nama, sumber dan parsial. Simpan bukti privat sebelum mengakui pekerjaan. Kegagalan transaksi atau bukti ambigu menghentikan langkah berikut. Jeda mempertahankan hak.
4. Setelah menghentikan eksekusi lama, cocokkan seluruh bukti dengan verify. Isi parsial yang sama. Panggil publish dalam transaksi dengan kendali pohon, pemeriksaan isi dan pencatatan niat persisten yang menolak pengulangan. Periksa hasil eksternal dan selesaikan kewajiban sebelum release. Jangan mengambil alih penanda yatim karena waktu berlalu.

Ulangi dengan `python3 tools/check.py bte` dan `python3 tests/macos/reservations.py`. Adapter Swift merupakan implementasi referensi terpisah dari kebijakan murni Blood. Host harus menjaga keaslian bukti dan stabilitas direktori. Bandingkan dan verifikasi di contoh dilakukan dalam transaksi sehingga berkas besar dapat menunda pendaftaran. Pencocokan nama konservatif dapat memilih akhiran tambahan. Timpa lokal tetap ditahan karena tidak tersedia bukti penggantian bersyarat.

## Bukti dan batas

Leader gpt-6.3-astra medium menulis spesifikasi, kode, tes dan dokumentasi. Seluruh pendamping memakai mode subagent. Architect Astra xhigh memeriksa rancangan. Developer Sol high menguji implementasi dan mengonfirmasi temuan. Debugger Sol high memeriksa BUG-001 dan BUG-003. Percobaan pertama BUG-002 terhenti oleh pemeriksaan host. Leader mereproduksi kegagalan dan Sol xhigh mengonfirmasi penyebabnya. Developer Sol medium menguji hasil perbaikan dan cakupan tambahan. Tiga Reviewer Sol high terpisah memeriksa perubahan dari 934d90f. Reviewer terakhir menyetujui f2c69fd. Tester Sol medium menguji daa4bb1. Identitas dan tingkat penalaran dikonfirmasi melalui turn_context Codex.

Gate pengembangan, review dan tes lulus pada revisi workflow `f17c313daca9fd3378391594174998f406b6434b2c67549124e0f498261cda52`. Sinkronisasi sesudah tes hanya mengubah dokumentasi dan status. Checkpoint mengadopsi centang yang telah dibuktikan. Tidak ada temuan terbuka.

Pengujian lintas paket produk tetap di 035. Hak hapus dan pemulihan cadangan produksi memerlukan bukti lanjutan. Untuk mundur, hentikan mutasi, pertahankan penanda dan bukti privat, lalu kembalikan inti dan adapter bersama. Tidak ada migrasi produk atau perubahan dependensi.

## Riwayat bte pada main

Target publikasi langsung ke origin/main tanpa PR atau merge. Commit penutupan dapat dilihat lewat `git log -1 --format=%H -- docs/scope/006-bte-reservasi-dan-konflik/final-report.md`. Tugas design untuk rancangan dan local untuk implementasi serta validasi.

| SHA | Tahap | Perubahan | Berkas |
|---|---|---|---|
| 4bcd2dd07e3b6f4a671b47d904b5873474b9887a | architect | docs(bte): tetapkan reservasi lokal dan pembekuan nama | 006-bte-reservasi-dan-konflik.md, 0003-reservasi-lokal.md |
| 7537da7e9fd38291f3a92c1035dc2dc956ec0cf0 | develop | feat(bte): lindungi hak lintas proses dan publikasi nama beku | reservation.blood, reservation_tests.blood, LocalPath.swift, Publication.swift, Reservations.swift, ReservationProbe.swift, reservations.py |
| 7cc9089efbe40aa21af3874d312289fba876e3dd | develop | docs(bte): catat bukti hak dan konflik lintas proses | 006-bte-reservasi-dan-konflik.md, development-report.md |
| 85093a1b15a3f525d3d0860423d25ffb417867a3 | review | docs(review): catat tiga hambatan publikasi lokal | review-report.md |
| 6651d9a1adf71f5dee7a746e3fa86765db03dd74 | develop | fix(bte): periksa komponen jalur, revisi akhir dan hak baca | BUG-001.md, BUG-002.md, BUG-003.md, LocalPath.swift, Publication.swift, ReservationProbe.swift, reservations.py |
| e96a2c0a5a656da14c4ffb6759d0684f8697b59b | develop | docs(bte): verifikasi tiga regresi adapter | development-report.md |
| d051b6dfbeb99dd29f0e80be25cd2a43ddc5bf30 | review | docs(review): minta bukti penolakan isi parsial salah | review-report.md |
| f2c69fd1ecffbf282bab63c90cee8174a89ddeec | develop | test(bte): tolak isi parsial salah sebelum mencatat niat | development-report.md, reservations.py |
| daa4bb18a9d7baa745f8de74e86f521d22131e69 | review | docs(review): setujui perlindungan reservasi dan nama | 006-bte-reservasi-dan-konflik.md, review-report.md |
| e78d47160a941edf53bedc3e17b79bcad19fdf16 | test | docs(test): catat penerimaan reservasi di macOS | 006-bte-reservasi-dan-konflik.md, test-report.md |
