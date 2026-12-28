# 0004. Antrean dan batas laju BDSM

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Anda bisa mendahulukan unduhan, membatasi laju dan menentukan jam pengiriman. Worker menunggu waktu yang tepat sebelum mencoba lagi.

## Context

[0003](0003-segmen-http.md) membatasi koneksi. Delapan permintaan satu file tetap satu unduhan. Worker memegang URL hanya selama proses hidup. [012](../bte/0005-kendali-dan-jadwal.md) menetapkan cara menghitung kuota dan tenggat. [024](../../scope/024-bdsm-antrean-dan-batas-laju.md) memasang kebijakan produk sebelum ada eksekutor pengiriman 026.

## Requirements

* AC-1. Buktikan tiga unduhan aktif secara bawaan, prioritas dan giliran antrean lama, dua pengiriman dan paling banyak dua per tujuan. Jeda manual bertahan setelah restart. Satu ID tidak mendapat dua slot.
* AC-2. Gunakan zona pilihan dan batas UTC untuk malam lintas tanggal. Sesudah lebih dari 72 jam luring, abaikan kesempatan yang lewat. Tahan pengiriman saat jaringan berbayar sesuai pilihan, saat daya tidak cukup atau saat persetujuan berubah.
* AC-3. Batasi byte per detik monoton secara global dan per file. Unduh dan baca balik jarak jauh berbagi arah masuk. Unggah memakai arah keluar. BTFS tidak berbagi kuota.
* AC-4. Untuk GET aman, 429, 503, timeout atau putus sementara menurunkan konkurensi. Hormati Retry-After dan paling banyak lima retry otomatis dengan jeda meningkat serta variasi acak. Waktu, login dan jaringan yang belum tersedia tidak memakai percobaan. Tolak pencampuran revisi.
* AC-5. Buktikan dependensi probe hanya ke inti, tanpa UI, tanpa modul dilewati dan tanpa pustaka tambahan. Tolak keluaran palsu dalam uji negatif.

## Options considered

Mengatur tiap handle curl sendiri membuat laju bergantung pada jumlah segmen. Penjadwal kedua di proses lain memerlukan pemilik dan protokol pemulihan baru. Memperluas loop tunggal memungkinkan pemeriksaan sebelum setiap pemberian slot.

## Decision

Pertahankan Blood, libcurl multi, Foundation dan SQLite sistem. Worker memutuskan penerimaan lewat satu kebijakan lokal. Tidak ada layanan baru. Gunakan IPC pemilik profil untuk pengaturan. Mulai dari tiga file, dua pengiriman, dua per tujuan, laju tanpa batas dan sepanjang hari.

## Rationale

Penulis tunggal dapat mendebit kedua penghitung sebelum menyerahkan byte ke konsumen. Menyimpan tenggat UTC memungkinkan pemeriksaan ulang setelah mati. Jam monoton menjaga kuota ketika jam kalender bergeser.

## Feature design

1. Simpan kebijakan profil, prioritas, ID, jumlah retry yang dimulai dan tenggat UTC. Perintah pengaturan menerima angka bulat dalam batas dan zona yang dikenal. Antrean memakai prioritas lalu FIFO, giliran keempat bagi yang paling lama. Kerja yang menunggu tidak mengambil slot aktif. Jeda dan batal mendahului pemberian slot. Setelah restart periksa reservasi, inode, hash dan minta lagi URL yang sama sesuai 0003.
2. Untuk pengiriman, hitung kejadian dari tanggal setempat saat ini dan kemarin, awal inklusif dan akhir eksklusif. Awal sama dengan akhir berarti sehari penuh. Simpan identitas pekerjaan dengan kejadian UTC. Gunakan jendela aktif saat tersambung kembali. Lewati malam yang sudah tutup. Pilih jam pertama untuk awal berulang, terakhir untuk akhir dan waktu sah berikut untuk jam hilang. Sebelum mengambil bagian baru, periksa ulang kondisi jaringan, daya, versi tujuan, jeda dan jam. 026 memasok kondisi, pekerjaan yang disetujui dan I/O tujuan. Verifikasi di sini memakai pekerjaan sintetis.
3. Tahan callback curl sebelum menerima potongan yang melebihi sisa detik. Lanjutkan pada detik berikut. Simpan debit sebagian pada permintaan sampai seluruh callback terbayar, lalu terima sekali. Periksa batas file serta anggaran global bersama pada loop yang sama. Baca ulang disk lokal untuk hash tidak memakai jaringan.
4. Simpan waktu terlama antara tenggat server (detik atau tanggal HTTP) dan UTC sekarang ditambah 1, 2, 4, 8, 16 detik serta 0 sampai 999 ms acak. Tahan jika meluap. Bagi dua batas koneksi host, minimum satu sampai pengaturan diatur ulang. Buang respons parsial di memori, kembalikan celah dan jaga segmen sah. Jangan ulang otomatis aliran tunggal yang sudah menulis. Login, izin dan integritas meminta tindakan pengguna. Retry manual juga menghormati tenggat.
5. Periksa graf dan hasil tautan biner. Angka dalam kurung adalah banyaknya referensi, bukan versi kontrak. Terima bilangan positif dengan satu sisi yang tepat dan skipped=0.

## Build plan

1. AC-5. Pisahkan koreksi regresi dan uji negatif dalam commit sendiri.
2. AC-1 dan AC-4. Kirim satu GET melalui worker ke server loopback, coba lagi lalu cocokkan hasil. Perluas ke antrean penuh, jeda, kegagalan dan restart.
3. AC-2 dan AC-3. Uji jam terkendali, dua arah, tujuan yang sama dan berbeda, lalu ukur unduhan nyata. Jalankan regresi workspace dan migrasi.

## Migration plan

Tambahkan tabel pada skema 4 setelah mencadangkan skema 3. Hentikan mutasi jika pemulihan gagal. Untuk kembali, hentikan worker dan pertahankan seluruh profil, registri serta file kerja. Pakai versi lama dengan salinan profil lama yang konsisten.

## Consequences

Batas per detik mengizinkan lonjakan di batas detik. Antrean tidak menyimpan URL rahasia dan membutuhkan masukan ulang sesudah proses berhenti.

## Follow-up

026 menguji beban gabungan dengan pengiriman nyata. 033 memegang pengukuran rilis. Bukti lokal di sini hanya mencakup bagian 024 dari AT03, AT15, AT16 dan AT17.
