# 007 · Salin lokal

Dua fitur selesai pada macOS Apple Silicon. [Spesifikasi 0004](../../specs/bte/0004-salin-lokal.md) mencakup BTE-014 dan sisi lokal BTE-018. [Verifikasi](development-report.md), [review independen](review-report.md) dan [uji penerimaan](test-report.md) mencatat hasil per kriteria.

## Mengulangi bukti

Jalankan `python3 tests/macos/local_copy.py` dari root untuk contoh 128 MiB. Dengan ruang cukup, `BTE_LARGE=1 python3 tests/macos/local_copy.py` memeriksa 4 GiB ditambah tiga byte. Runner membuat direktori privat, membangun host Swift dan konsumen Blood, lalu memakai berkas lokal. Uji akhir menghasilkan isi identik menurut cmp dan RSS puncak proses verifikasi 12206080 byte.

Host tepercaya menyediakan pohon stabil pada satu volume. Setiap pekerjaan memiliki direktori privat baru, terpisah dari input, output dan shared. Setelah daftar sumber dan pemilihan nama, start membekukan rencana. Resume mempertahankan sumber dan memakai prefiks yang lolos pemeriksaan. Niat tanpa hasil pasti meminta rekonsiliasi. Hasil ukuran saja berarti **Terkirim · Belum terverifikasi**. Verify memberi izin baca balik. Perbedaan isi mengisolasi hasil secara logis. Host bertanggung jawab atas pelepasan hak sesudah seluruh kewajiban selesai.

## Batas dan pemulihan

Pemeriksaan ulang membaca sumber dan prefiks. Transaksi panjang dapat menunda pemilik lain. Bukti mencakup kematian proses, tanpa simulasi mati listrik. Pengujian kuota dan ETag memakai masukan terkendali. Protokol lain, keputusan hapus, AT08, AT12 dan TF06 tetap menunggu scope masing masing. Untuk mundur, hentikan worker, pertahankan jurnal, penanda serta berkas sampai rekonsiliasi lalu kembalikan kode dan tes bersama. Tidak ada perubahan dependensi atau migrasi produk.

## Pelaksanaan

Leader gpt-6.3-astra medium menulis spesifikasi, kode dan tes di sesi utama. Seluruh pendamping memakai mode subagent. Architect Astra xhigh memetakan batas kode, Sol high memeriksa silang keputusan. Developer Sol high memeriksa integrasi awal. Sol medium memvalidasi integrasi Blood dan perbaikan berikutnya. Dua Debugger Sol high membuktikan penyebab [memori](bugs/BUG-001.md) dan [hitungan referensi](bugs/BUG-003.md) di salinan privat. Tiga Reviewer Sol high independen meminta [cakupan waktu](bugs/BUG-002.md), menyetujui perbaikan dan mengonfirmasi regresi terakhir. Dua Tester Sol medium menguji a582ffb dan d1d9b0d. Model dan upaya dikonfirmasi dari turn_context Codex.

Semua gate teknis lulus pada revisi workflow `2d8ecfc98067b5c04a02ae7880b2a1d592fe5e29f3cb649c98ec9720e2f73cca`. Review terakhir mencakup 95db1d9 sampai 8137327. Tidak ada temuan terbuka. Sesudah pengujian hanya laporan, changelog dan status yang berubah. Sinkronisasi mengadopsi centang berdasarkan bukti yang sudah lulus.

## Riwayat bte pada main

Target pengiriman langsung ke origin/main tanpa PR atau merge. Commit penutupan dapat dilihat dengan `git log -1 --format=%H -- docs/scope/007-bte-salin-lokal/final-report.md`.

| SHA | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| 4c63c196ba01136a1cae39103d8f97dd3817f3c4 | architect · design | docs(bte): tetapkan pemulihan salinan dan bukti per versi | 007-bte-salin-lokal.md, 0004-salin-lokal.md |
| 758df4e5729323d29ea06d117550e5b317d4faca | develop · local | feat(bte): pulihkan salinan lokal dan nilai bukti versi akhir | main.blood, BUG-001.md, integrity.blood, integrity_tests.blood, LocalCopy.swift, CopyProbe.swift, local_copy.py |
| 056e9c61a9aeec6bcd4d08d13107fde517c68520 | develop · local | docs(bte): catat bukti salinan dan pemulihan lokal | 007-bte-salin-lokal.md, development-report.md |
| 947f6f08ac7567932417fe851f05b7c991d68977 | review · local | docs(review): catat celah uji waktu checkpoint dan bukti | review-report.md |
| e0603a519f910cae1d793136d89fd5c716dda586 | develop · local | test(bte): pisahkan pemicu waktu dan ukuran checkpoint | BUG-002.md, development-report.md, integrity_tests.blood, LocalCopy.swift, CopyProbe.swift, local_copy.py |
| a582ffbc22288432d5c63b83b309867928cbb98d | review · local | docs(review): setujui pemulihan dan integritas salinan lokal | 007-bte-salin-lokal.md, review-report.md |
| 8137327a5b75a98f8e86ce9dba6329809394734f | develop · local | test(macos): perhitungkan tiga referensi integritas probe | BUG-003.md, development-report.md, verify.py |
| d1d9b0df12f72a2dd66c7ad4ceb07d515f0fb87d | review · local | docs(review): konfirmasi peta dependensi dan bukti probe | review-report.md |
| cc480488840e281ab2494af6d58cfdfbd6a2dbd7 | test · local | docs(test): catat hasil uji penerimaan lokal dan regresi Mac | 007-bte-salin-lokal.md, test-report.md |
