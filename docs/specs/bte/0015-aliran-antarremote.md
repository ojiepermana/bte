# 0015. Aliran antarremote dengan satu blok

**Date**: 2027-01-02
**Status**: Accepted

## Summary

[037](../../scope/037-bte-aliran-antarremote.md) memenuhi BTE-022 di inti luring. Worker aktif mengalirkan byte dari satu revisi ke satu sesi tujuan. Host tetap mengurus koneksi, izin, jurnal tahan restart dan verifikasi akhir sesuai [kontrak BTE](../../bte.md).

## Context

[Staging 025](0013-staging-lokal.md) memerlukan ruang untuk seluruh objek. Streaming menghemat ruang itu selama kedua koneksi aktif. Putus setelah pengiriman sebelum balasan membuat posisi penerima tak pasti.

## Requirements

* AC1. Pratinjau relay yang dipilih eksplisit untuk ukuran S memakai dua koneksi, S masuk, S keluar dan nol staging lokal. Pertahankan validasi izin, batas, konflik dan kapasitas tujuan. Tolak ukuran tak diketahui dan rute selain antarremote.
* AC2. Alirkan byte nyata secara berurutan. Penerima macet atau kredit nol menghentikan pembacaan. Batasi isi antrean per pekerjaan hingga 16 MiB. Ukur masuk, keluar dan progres unik secara terpisah, termasuk saat pengiriman parsial dan pengulangan.
* AC3. Putus di sisi mana pun menghentikan I/O sampai dua bukti baru cocok. Tolak bukti hilang, kedaluwarsa, berlainan atau di luar rentang. Tawarkan staging atau percobaan baru yang memerlukan persetujuan.
* AC4. Akhir aliran hanya menandakan byte terkirim. Tetap tahan publikasi otomatis, klaim verifikasi dan penghapusan sumber.

## Options considered

Antrean beberapa blok bisa menutupi latensi, namun perlu membagi anggaran dan melacak beberapa pengakuan tertunda. Satu blok lebih mudah diaudit dengan biaya waktu tunggu lebih lama.

## Decision

Gunakan satu blok dan kendali tarik oleh penerima. Pertahankan staging sebagai jalur lama. Kontrak adapter netral memungkinkan uji dengan dua ujung sintetis tanpa SDK atau layanan nyata.

## Feature design

| Nilai | Asal |
|---|---|
| Biaya | preview dari Source, Route, Grant dan Conditions |
| Batas baca | minimum sisa objek, ruang blok dan kredit kedua arah dari worker |
| Lalu lintas | panjang aktual yang dibaca dan dikirim, termasuk byte ulang |
| Posisi | pengakuan tahan lama dari tujuan dan bukti sumber bisa membaca tepat di sana |

Alur siap → baca → tulis parsial sampai habis → siap atau terkirim. Setiap operasi memeriksa batas sebelum mengubah keadaan. Worker menserialkan panggilan dan memberikan kredit yang sudah memperhitungkan jadwal. Hitungan 64 bit menolak luapan.

Saat putus, buang isi tentatif dan tahan kedua sisi. Worker memasok bukti segar untuk percobaan yang sama, terikat identitas sumber beserta revisi dan hak, tujuan beserta sesi dan prasyarat. Posisi harus sama, setidaknya sebesar pengakuan terakhir dan paling jauh sebesar batas kiriman yang mungkin diterima. Panjang yang sama saja tidak membuktikan isi. Setelah gagal, persetujuan eksplisit hanya menghasilkan pilihan untuk rencana baru dengan validasi baru. Jangan otomatis menimpa atau menurunkan metode.

## Build plan

1. Buktikan satu aliran byte melalui inti Blood dan dua adapter uji. Tambahkan pratinjau dan uji tekanan balik, batas serta penulisan pendek.
2. Uji putus baca dan tulis, balasan hilang, bukti salah, pengulangan, pilihan pemulihan dan akhir kosong. Bandingkan isi sumber dengan hasil gabungan.
3. Jalankan pemeriksaan workspace dan regresi dua salinan HEAD. Tinjau perubahan terhadap AC1 sampai AC4.

## Consequences

Ukuran dan bukti yang belum diketahui menahan pekerjaan. Tidak ada migrasi, rahasia atau SDK baru. Untuk mundur, hentikan pemilihan streaming dan pertahankan sesi yang belum direkonsiliasi. Aktivasi BTFS tetap milik 042. Kualifikasi layanan tetap pada adapter terkait.
