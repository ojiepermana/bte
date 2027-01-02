# 0010. Transfer GCS dengan generasi dan posisi persisten

**Date**: 2027-01-02
**Status**: In Progress

## Summary

Anda dapat membaca objek pada generasi yang dipilih dan melanjutkan unggahan dari byte yang disimpan server. Jika hasilnya meragukan, sumber tetap tersedia dan worker menahan penulisan.

## Context

Scope 020 memakai bukti isi 0004, kendali 0005 dan hasil rekonsiliasi 0007. Profil produk dan staging tetap di scope hilir. Tidak ada migrasi data produk.

## Requirements

* AC-1. Daftar semua halaman dalam bucket dan prefiks yang diizinkan. Pertahankan nama objek apa adanya. Baca metadata dan isi sesuai generasi ke berkas baru. Cocokkan ukuran dan CRC32C penuh sebelum publikasi lokal.
* AC-2. Buat hanya bila kosong dengan ifGenerationMatch=0. Perubahan metadata objek uji wajib memakai ifGenerationMatch dan ifMetagenerationMatch yang tepat. Jangan mengganti isi. Tolak nama terisi, generasi basi dan penulis pesaing. Bedakan metageneration dari generation.
* AC-3. Sesudah restart periksa status sesi, kirim hanya sisa mulai posisi persisten. Tahan bukti ambigu atau di luar niat, sesi hilang dan perubahan sumber. Dukung berkas kosong dan posisi 64 bit.
* AC-4. Setelah balasan akhir hilang, adopsi sekali hanya hasil yang terbukti cocok. Tahan konflik dan ketidakpastian tanpa membuat sesi baru. Isolasi bukti isi yang salah.
* AC-5. Ikat izin pada akun, profil dan rute. Hormati jeda dan veto batal lintas restart. Lindungi token dan URI sesi. Kedua produk tetap mandiri tanpa aktivasi GCS.

## Options considered

Daftar bagian S3 tidak mewakili urutan byte GCS. SDK yang mengulang otomatis menyulitkan pemeriksaan niat sebelum efek. Pilih JSON API dan satu permintaan per keputusan melalui transport sistem.

## Decision

Pakai fungsi murni Blood di packages/bte dan probe sebagai penghubung keputusan. Adapter macOS di providers/gcs memegang HTTP, penyimpanan privat dan verifikasi. Build pengembangan hanya menerima loopback. Build kualifikasi terpisah hanya mengizinkan origin resmi HTTPS dan token berumur pendek dari autentikasi resmi milik operator uji. Tanpa profil bawaan atau akun pribadi. **Implementation skills** tidak ada tambahan.

## Rationale

Respons terakhir bisa hilang setelah objek terbit. Memeriksa identitas operasi dan isi memberi dasar adopsi tanpa menambah versi kedua.

## Feature design

| Aksi | Sumber nilai dan batas |
|---|---|
| GET daftar, metadata dan media | Host memasok akun, revisi profil, origin, bucket, prefiks, hak, masa berlaku dan nama. Encode nama sebagai satu komponen. Server memasok pageToken berikut, generation, metageneration, size dan crc32c. Tolak token siklik dan hasil di luar rute. Baca dengan kondisi generasi, periksa kembali versi, CRC32C Castagnoli dalam Base64 urutan jaringan dan ukuran. Gunakan berkas sementara privat dan publikasi eksklusif |
| POST resumable | Satu penulis per jurnal versi dikenal. Simpan atomik niat, UUID operasi, rute, kondisi, ukuran dan sidik isi kuat sumber sebelum efek. Ikat UUID pada metadata objek. Gunakan kondisi nol untuk unggah dan pasangan versi dari observasi host untuk PATCH metadata. Periksa kondisi pada awal dan sebelum finalisasi. Tahan 412 tanpa fallback |
| PUT sesi | Simpan Location hanya di penyimpanan privat terpisah dengan akses pemilik. Tolak perpindahan origin dan redirect, jangan log rahasia. Jurnal menyimpan posisi diakui dan ujung rentang yang akan dicoba sebelum mengirim. Kirim blok kelipatan 256 KiB kecuali ekor dengan memori terbatas. Gunakan X-Goog-Hash untuk CRC32C seluruh objek saat final |
| PUT status | Content-Range bytes */N. Pada 308 terima hanya rentang kontinu dari nol, posisi berikutnya ujung inklusif tambah satu tanpa luapan. Tanpa Range berarti nol hanya jika konsisten dengan jurnal. Tolak kemunduran, lompatan, respons cacat atau tidak maju saat pengiriman |
| GET rekonsiliasi | Periksa tujuan setelah niat akhir. Cocokkan akun, bucket, nama, UUID, generasi sah, ukuran dan CRC sumber terhadap metadata server. Simpan satu hasil persisten. Gunakan kategori 0007. Akses hilang, identitas berubah atau finalisasi belum jelas menahan retry dan pembersihan |

Jangan mengandalkan pemeriksaan GET sebagai jaminan atomik. Kualifikasi wajib membuktikan perlindungan penulis pesaing sampai publikasi. Jika layanan tidak menjaminnya, kemampuan tetap tertutup. Tidak ada penghapusan sumber, rename, copy server atau klaim resume unduhan.

## Build plan

1. Buktikan satu objek sintetis dari daftar ke berkas lokal lewat server HTTP privat dan probe. Uji halaman, nama khusus, izin, generasi dan korupsi (AC-1, AC-5).
2. Hubungkan keputusan Blood dengan jurnal dan sesi. Uji kondisi, balapan, data kosong, lebih dari 4 GiB, putus sebelum pengakuan, restart proses dan status salah (AC-2, AC-3).
3. Putus balasan akhir dan pulihkan dua kali. Hitung versi dan efek, uji konflik, pembatalan, kedaluwarsa dan sanitasi (AC-4, AC-5). Jalankan regresi inti, kedua aplikasi dan dua klon bersih.

## Consequences

Jurnal dan rahasia perlu dipertahankan saat status belum pasti. Untuk mundur hentikan pemanggilan provider dan pertahankan bukti. Adapter tidak didaftarkan di paket produk.

## Follow-up

Matriks kualifikasi per AC berada di [scope 020](../../scope/020-bte-transfer-gcs.md). Hanya tahap lokal membuka pengembangan hilir.

## References

[Unggah dan status](https://docs.cloud.google.com/storage/docs/performing-resumable-uploads), [kondisi generasi](https://docs.cloud.google.com/storage/docs/request-preconditions), [validasi](https://docs.cloud.google.com/storage/docs/data-validation).
