# 0002. Unduhan publik ke file lokal

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Anda dapat meninjau tiap tautan, memilih nama dan folder lalu menemukan hasil di Finder. BDSM menyimpan bagian yang gagal secara terpisah. Hasil tidak pernah dibuka otomatis.

## Context

[Worker 0001](0001-worker-unduhan.md) menguasai database dan IPC (pesan lokal). Satu aliran baru dan pilihan Tanpa transfer cukup untuk membuktikan batas publikasi di macOS. BTE hanya menerima hasil final bila kelak ada tujuan.

## Requirements

Sebagai pengguna saya ingin mengoreksi satu masukan tanpa kehilangan yang lain dan memperoleh tepat satu hasil yang dapat diperiksa.

* AC-1. Tiga baris termasuk satu salah memberi dua pilihan dan alasan yang dapat dikoreksi. Tinjau sumber, nama, folder, ukuran atau belum diketahui, akun publik, kategori, tag, prioritas, sekarang dan Tanpa transfer. Duplikat menunjukkan pekerjaan lama dan perlu keputusan.
* AC-2. HTTP memerlukan persetujuan. Tolak sertifikat salah, kredensial dan pengalihan berisiko. Buktikan byte kerja dan status desktop nyata saat server mengirim 200.
* AC-3. Tolak respons terpotong, rentang hilang, ukuran atau checksum salah, perubahan isi serta kegagalan tulis. Tidak ada hasil final, evaluasi atau rencana untuk kegagalan tersebut.
* AC-4. Lindungi kerja dan tujuan hingga evaluasi. Nama lama dan slot yang berubah tetap utuh. Setelah crash di sekitar rename, hasil yang cocok mendapat satu artefak dan satu evaluasi per generasi, nol rencana. Tandai asal dan tawarkan lokasi dari riwayat.

## Options considered

Unduhan langsung pada UI sederhana tetapi berhenti saat jendela ditutup. NSURLSession mengelola jaringan sendiri tetapi memerlukan jembatan callback ke penulis. Libcurl multi menyatu dengan loop pekerja namun perlu mengatur waktu tunggu sendiri.

## Decision

Gunakan libcurl sistem pada worker dan panel AppKit lewat adapter jendela Blood UI. Ikuti kontrak 006 untuk hak dan 007 untuk pembuktian hasil. Batasi ke folder lokal yang ada pada volume kerja agar rename eksklusif tetap atomik.

## Rationale

Satu penulis mengurutkan keputusan duplikat dan efek. Menyalin antarvolume membutuhkan protokol lain. Menyimpan URL mentah untuk retry membawa risiko kebocoran.

## Feature design

| Entitas | Identitas dan hubungan | Nilai |
|---|---|---|
| downloads | ID integer, satu per pilihan | Sidik URL tanpa fragmen, generasi, versi, status, ukuran opsional, identitas kerja dan progres |
| public_files | Kunci asing download unik | Folder fisik dan identitasnya, nama, kategori, tag, prioritas, pemilik UUID, bukti SHA256 opsional sampai siap |
| segments dan reservations | Banyak per download | Rentang byte dan sidik, hak objek dan slot beserta leluhur |
| artifacts, evaluations, history | Satu hasil per pasangan unduhan dan generasi, satu evaluasi aturan lokal tetap, riwayat dapat dihapus | Lokasi, perangkat, inode, panjang, sidik, waktu sistem dan keputusan lokal |

**API surface dan Value sourcing**. UI memisahkan baris, menurunkan nama dari jalur dan meminta koreksi. Panel menampilkan peringatan sebelum mulai. Kirim satu pilihan JSON terbatas per pesan versi 1 lewat soket UID 008. Worker memeriksa kembali bentuk, nama tunggal aman, folder dan konfirmasi. Balas dengan ID atau kesalahan tetap. Duplikat memakai sidik dan konfirmasi eksplisit. Status berkala dari downloads. Buka lokasi hanya atas aksi pengguna untuk ID dengan riwayat dan identitas artefak cocok.

**State transitions**. Baru → aktif → bukti siap → rename eksklusif → selesai. Bila gagal, tahan dengan alasan. Jangan menambahkan respons ke parsial. Setelah restart tanpa bukti lengkap minta unduhan baru. Jangan mengulang jaringan otomatis.

**Key invariants**. Cadangkan v2 sebelum migrasi bertanda ke v3. Pertahankan jalur v1. Daftarkan hak format 006 sebelum aliran. Buat berkas privat eksklusif. Flush sebelum checkpoint, sasaran dua detik atau 16 MiB. Terima hanya 200 lengkap dengan representasi identity. Cocokkan cakupan dari nol, ukuran bila diketahui, SHA256 penerbit dari Digest atau Content-Digest bila ada dan sidik hasil baca ulang. Simpan niat sebelum rename. Periksa ulang folder, slot, hak, identitas serta isi. Hanya satu dari nama kerja atau akhir boleh menunjuk bukti siap. Satu transaksi menyimpan artefak, evaluasi Tanpa transfer, riwayat dan status. Lepas hak setelah commit. Keraguan menahan mutasi.

**Security model**. Tanpa akun, cookie, userinfo, pengalihan otomatis atau rahasia di log, argumen dan database. TLS sistem. Terapkan karantina macOS bila tersedia. Tidak ada konfigurasi produksi baru.

**Keputusan pemeriksaan silang**. Tinjau baris secara berurutan dengan opsi perbaiki atau lewati. Alasan membedakan URL, nama, folder, HTTP dan duplikat. Bekukan nama baru yang disetujui sebelum efek, tahan jika direbut. Simpan digest penerbit bila ada dan bedakan dari verifikasi transport di riwayat. Pertahankan metadata kerja pada hasil selesai sebagai bukti historis, periksa artefak di lokasi akhir. Gunakan pemilik tetap untuk menyelesaikan pelepasan hak sesudah restart, termasuk crash setelah evaluasi. Hapus riwayat hanya menghapus tampilan.

## Build plan

1. Buktikan GET publik sampai byte kerja di profil privat dan status worker (AC-2).
2. Uji panel, pilihan per baris dan konfirmasi duplikat dengan tiga masukan (AC-1).
3. Uji TLS salah dan pengalihan, respons terputus, isi berubah, checksum dan disk penuh (AC-2, AC-3).
4. Matikan proses sebelum dan setelah rename. Bandingkan slot, hak, riwayat, hasil dan jumlah evaluasi sesudah dua restart (AC-4).

## Consequences

Hasil tetap lokal. Perpindahan volume dan bukti ambigu memerlukan tindakan. Untuk mundur, hentikan worker, pertahankan jurnal, bagian, hak dan hasil lalu pulihkan cadangan konsisten dengan paket kompatibel.

## Follow-up

013 menambah segmen dan pemulihan jaringan. Site, jadwal dan otomasi mengikuti scope masing masing.
