# 0003. Segmen HTTP dan pemulihan

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Anda dapat melanjutkan unduhan publik dari bagian yang kurang, memilih beberapa pekerjaan dan melihat alasan pekerjaan dilewati.

## Context

Worker [0002](0002-unduhan-pertama.md) menerima satu aliran dan memeriksa satu bukti sebelum publikasi. URL hanya ada di memori. Kebutuhan BDSM-004 sampai BDSM-006 meminta bukti per bagian dan kendali yang bertahan setelah restart.

## Requirements

* AC-1. Setelah percobaan nyata, mulai dua permintaan bila cukup ruang, tambah satu hanya ketika laju meningkat. Maksimum delapan per file dan host serta 16 global. Buktikan offset di atas 4 GiB, tanpa tumpang tindih, dan pembatalan segera.
* AC-2. Terima 200 baru sekali, termasuk ukuran tak diketahui tanpa persentase. Untuk bagian, periksa 206, sumber, validator kuat, encoding, batas, panjang badan dan total. Tahan login, perubahan revisi, 200 saat lanjut dan 416 tanpa bukti lengkap. Tawarkan salinan terpisah.
* AC-3. Flush sebelum transaksi setiap dua detik atau 16 MiB, mana lebih awal. Setelah proses mati, ambil hanya celah. Verifikasi hash bagian serta seluruh hasil. Hentikan tulis pada gangguan disk, tidur atau volume hingga pemeriksaan ulang.
* AC-4. Tampilkan pilihan dan hasil sah atau terlewat untuk jeda, lanjut, retry, urutan dan batal dengan pilihan simpan atau bersihkan. Jeda bertahan lintas proses.

## Options considered

Satu aliran memakai sedikit memori namun harus mengulang saat koneksi putus. Menulis langsung dari setiap callback berisiko mengubah parsial sebelum panjang akhir diketahui. Penyangga kecil membatasi biaya pembuktian.

## Decision

Gunakan libcurl multi yang sudah terhubung, SQLite sistem dan panel AppKit dari Blood UI. Worker tetap satu penulis. Pertahankan registrasi dan publikasi eksklusif 0002.

## Rationale

Respons lengkap dapat ditolak tanpa menulis satu byte pun. Pembatasan ukuran per permintaan menjaga memori dan kesempatan worker membaca perintah. Tidak ada penyimpanan baru untuk tautan akses.

## Feature design

* Minta rentang awal hingga 1 MiB. Untuk 206 tanpa validator kuat yang sah, coba aliran utuh baru sekali tanpa Range. Untuk 206 yang sah, simpan ETag kuat pada downloads.validator, ukuran dari Content-Range dan representasi identity. Gunakan If-Range sesudahnya. Hanya akun publik tanpa akun Site dan hash URL asli yang sama boleh melanjutkan. Minta ulang URL sesudah restart. Tolak URL berbeda meskipun ETag sama. Tautan provider menunggu 016.
* Bagi celah terpanjang dengan offset setengah terbuka 64 bit. Sisihkan bagian aktif sebelum mengirim. Bandingkan byte per waktu monoton dalam jendela pengukuran berturut. Ambil sampai 1 MiB per bagian. Tambah satu slot setelah peningkatan minimal 5% pada jendela dua detik penuh. Tarik tambahan yang tidak membantu. Tahan kegagalan sampai retry manual. Retry otomatis milik 024. Batasi permintaan termasuk probe dan aliran tunggal.
* Alirkan 200 baru langsung ke file kerja. Periksa Content-Digest per respons dan hash keseluruhan dari baca balik berurutan. Setelah validasi 206 simpan dengan pwrite. Fsync mendahului commit rentang, SHA256, panjang logis tertinggi dan progres berupa jumlah byte sah. Sebelum lanjut cocokkan inode, volume, hak, reservasi dan hash tiap bagian. Hanya cakupan persis dari nol sampai total dan baca balik yang cocok boleh menjadi bukti final 0002. Untuk 416 cocokkan ETag serta total lagi dan tahan setiap celah.
* Panel memakai IPC lokal dengan pilihan ID dan versi eksplisit, satu pesan per ID. Worker memeriksa status per ID dan mengembalikan hasil per pilihan. Jeda menyimpan paused. Lanjut membuka kembali pekerjaan yang dijeda, retry menangani waiting. Simpan prioritas Tinggi atau Rendah pada public_files dan dahulukan prioritas tinggi saat memberi slot. Jeda mempertahankan reservasi. Batal melepaskan handle sebelum membersihkan file privat yang terbukti milik pekerjaan. Pertahankan status batal saat restart dan jangan sentuh hasil final. HTTP biasa tetap meminta izin.

## Build plan

1. Uji satu file nyata dari probe sampai hash lalu perluas ke rentang paralel, respons salah dan batas koneksi (AC-1, AC-2).
2. Matikan worker sesudah checkpoint acak, cocokkan log permintaan, hash dan kegagalan lingkungan (AC-3).
3. Hubungkan kendali panel dan worker lalu uji pilihan campuran, restart, batal dan offset besar dengan server lokal (AC-4, AC-1).

## Migration plan

Gunakan skema 3. Parsial lama tanpa validator tetap disimpan. Untuk rollback hentikan worker dan simpan profil beserta registri dan bagian. Gunakan paket lama hanya dengan profil lama yang cocok.

## Consequences

Biaya tambahan berupa permintaan kecil dan baca balik lokal. Izin baru untuk sumber lain selalu memerlukan pekerjaan terpisah pada tahap ini.

## Follow-up

Integrasi akun 016, bantuan browser 019, penjadwalan 024 dan pengujian kandidat 033 tetap terpisah.
