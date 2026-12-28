# 0004. Salinan lokal dengan bukti versi akhir

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Pengembang dapat menyalin satu berkas lokal tanpa jaringan. Setelah proses terhenti, worker memeriksa bagian yang sudah tersimpan. Pemilik sumber dapat melihat apakah isi tujuan terbukti sama.

## Context

Reservasi 0003 melindungi nama. Proses masih dapat mati setelah menulis data atau memindahkan berkas tetapi sebelum mencatat hasil. Ukuran yang sama menyembunyikan perubahan satu byte.

## Requirements

* AC-1 (BTE-018). Daftar, baca dan tulis berkas lokal termasuk kosong lewat host tanpa UI. Batasi buffer isi. Periksa kapasitas. Bandingkan hasil dan sumber secara independen.
* AC-2. Setelah SIGKILL, lanjutkan hanya prefiks persisten yang cocok. Tolak revisi berubah, parsial rusak, hak hilang dan slot direbut. Rekonsiliasi niat tanpa menerbitkan dua kali.
* AC-3 (BTE-014). Simpan bukti lengkap per versi. Satu byte berbeda mengisolasi hasil. Pertahankan sumber.
* AC-4. Ukuran atau ETag multipart saja berarti Terkirim · Belum terverifikasi. Hanya izin eksplisit membuka baca balik akhir. Tahan perubahan versi, kirim ulang dan hapus.

## Options considered

Menyalin ulang dari nol memerlukan sedikit metadata tetapi membuang kemajuan. Jurnal satu prefiks memerlukan pembacaan ulang namun cukup untuk satu aliran berurutan. Peta bagian bebas urutan menambah biaya tanpa manfaat pada jalur ini.

## Decision

Pilih satu prefiks dan satu bukti per versi. Inti Blood menentukan derajat bukti. Adapter referensi Swift memakai CryptoKit dan reservasi SQLite sistem yang sudah tersedia. **Implementation skills**: tidak ada tambahan.

## Rationale

Satu batas byte dan SHA256 cukup untuk memeriksa seluruh prefiks tanpa memuat berkas dalam memori. Niat persisten memungkinkan pemeriksaan nama setelah proses mati.

## Feature design

Host tepercaya menguasai pohon lokal stabil selama setiap operasi. Pisahkan sumber, tujuan dan ruang privat pekerjaan pada satu volume. Satu direktori privat baru per pekerjaan. Simpan jurnal privat format 1 secara atomik. Serialkan pelaksana melalui transaksi reservasi 0003. Jangan pakai kembali penanda yatim. Tanpa kendali pohon, hak, kapasitas atau bukti yang diperlukan, tahan operasi.

1. Daftar nama di direktori sumber. Mulai dengan pilihan berkas dan nama tujuan dari host. Ambil Publication dengan UUID pemilik, generasi, parsial eksklusif dan nama beku. Bekukan ukuran, revisi LocalPath dan SHA256 penuh sumber sebelum menerima pekerjaan.
2. Saat melanjutkan, cocokkan hak, jalur, objek dan revisi sumber beserta isi. Periksa parsial serta SHA256 rentang [0, akhir) 64 bit. Abaikan ekor tentatif. Salin sisanya per blok paling besar 1 MiB. Setelah sinkronisasi, simpan batas serta hash setiap 16 MiB atau 2 detik, mana lebih awal, dan saat selesai.
3. Periksa seluruh parsial. Simpan niat dengan syarat Publication sebelum rename eksklusif. Bila niat ditemukan, hanya adopsi objek parsial yang sudah berpindah ke nama dan induk beku, dengan ukuran dan isi terbukti cocok serta parsial asal hilang. Tahan niat ambigu. Jangan mengulang rename.
4. Catat hasil transport, nama dan versi LocalPath akhir. Baca balik berizin memeriksa stabilitas sebelum dan sesudah. Simpan metode, algoritme, jumlah byte, nilai harapan sumber, nilai teramati, versi, waktu UTC sistem dan hasil. Bukti lemah dapat ditingkatkan untuk versi yang sama. Isolasi logis bersifat terminal, tanpa timpa, hapus atau publikasi ulang. Biarkan host menyelesaikan kewajiban reservasi secara eksplisit.

| Operasi | Sumber nilai dan keputusan |
|---|---|
| Daftar dan mulai | Host memberi akar fisik, nama tunggal, kontrol dan ruang kerja. LocalPath memakai UUID volume, inode, ukuran, mtime dan ctime. UUID volume dan inode tetap saat rename. |
| Lanjut | Setelah memotong ekor tentatif milik sendiri, bandingkan ruang bebas sistem berkas tujuan dengan ukuran sumber dikurangi batas persisten. Kegagalan tulis menahan progres. |
| Rekonsiliasi | Niat dengan parsial tersisa meminta pemeriksaan host. Jika tujuan tersedia tetapi izin belum ada, jangan adopsi niat. |
| Verifikasi | Host menyetujui satu pembacaan atas objek hasil operasi atau versi tersimpan yang masih sama. Revisi berubah saat membaca menahan hasil. ETag multipart berasal dari contoh metadata adapter dalam uji inti saja. |

## Build plan

1. Buktikan satu salinan melalui adapter dan proses contoh, lalu interupsi dan pemulihan (AC-1, AC-2).
2. Tambahkan kebijakan Blood dan bukti host. Uji perubahan satu byte, penolakan izin dan versi baru (AC-3, AC-4).

## Consequences

Pemulihan membaca ulang sumber dan prefiks. Transaksi panjang membatasi konkurensi. Jaminan meliputi kematian proses pada pohon terkendali. Tidak ada migrasi produk. Untuk mundur, hentikan eksekusi dan pertahankan jurnal, penanda serta berkas sampai rekonsiliasi.

## Follow-up

Kualifikasi volume lain dan protokol di 015, keputusan sumber di 023 dan staging di 025.

## References

[PRD](../../bte.md) · [Reservasi](0003-reservasi-lokal.md) · [Scope](../../scope/007-bte-salin-lokal.md)
