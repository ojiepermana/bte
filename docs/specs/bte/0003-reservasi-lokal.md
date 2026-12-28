# 0003. Reservasi lokal sampai publikasi

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Dua worker dapat membaca sumber yang sama. Saat salah satunya terhenti, worker lain tetap menghormati haknya. Pengguna mendapatkan nama yang sama sesudah restart.

## Context

Pekerjaan 0002 dapat melampaui umur proses. Nama yang berbeda bisa merujuk objek yang sama. Satu keputusan mengikat masa berlaku hak atas objek dan slot selama pekerjaan berlangsung.

## Requirements

* AC-1 (BTE-017). Dua pembaca bertahan melewati jeda dan kematian proses. Pindah, timpa, rename induk, penghapusan dan perebutan parsial gagal sampai pemilik terakhir melepas hak dan pemeriksaan baru lulus.
* AC-2. Gagal daftar, pemilik atau generasi salah, yatim dan versi asing tidak memberi hak mutasi. Pekerjaan terpisah tetap berjalan. Dua pesaing eksklusif mendapat paling banyak satu pemenang.
* AC-3 (BTE-012). Pilih nama baru secara bawaan, termasuk benturan kapitalisasi dan Unicode. Tanya, lewati dan bandingkan tidak menulis. Timpa memerlukan persetujuan khusus untuk revisi itu dan jaminan penggantian bersyarat.
* AC-4. Tolak alias, tautan, putaran, keluar akar dan tujuan dalam pohon sumber. Setelah crash gunakan nama beku. Slot yang direbut, revisi berubah dan jaminan hilang menghentikan publikasi tanpa mengubah pengganti.

## Options considered

Kunci proses saja murah tetapi hilang saat crash. Penanda dengan transaksi SQLite memerlukan ruang lokal dan rekonsiliasi tetapi mempertahankan hak setelah proses mati.

## Decision

Gunakan transaksi penulis SQLite dengan kunci OS untuk penanda format 1. Blood murni menentukan kompatibilitas hak dan keputusan konflik. Adapter referensi Swift macOS membuktikan kontrak di luar inti dengan SQLite sistem. **Implementation skills**: tidak ada tambahan.

## Rationale

Transaksi pendek dapat mengambil semua hak sekaligus. Basis data koordinasi terpisah dari jurnal privat kedua produk. Tidak perlu layanan baru.

## Feature design

| Entitas | Kunci dan hubungan | Nilai wajib dan asal |
|---|---|---|
| Pekerjaan privat | Satu ID acak per pekerjaan, satu generasi positif | Worker tepercaya menyimpan ID, generasi dan kebutuhan sampai selesai, termasuk retensi |
| Penanda | Banyak per pekerjaan, unik per sumber daya dan pemilik | Kunci buram dari identitas volume dan objek atau induk dan nama ternormalisasi, pemilik buram, generasi, akses baca atau eksklusif, versi |
| Pilihan privat | Satu per tujuan pekerjaan | Worker menyimpan nama literal, identitas induk, revisi sumber dan syarat slot sebelum efek. Jurnal 0002 tetap milik host |

Worker satu pengguna pada satu Mac menggunakan direktori koordinasi privat yang sama. Hanya host tepercaya memberi bukti pekerjaan aktif dan berhenti. Tidak ada jalur, antrean, kredensial atau isi jurnal di tabel bersama. Basis data lokal harus tetap tersedia. Jangan membuat ulang penyimpanan yang hilang saat melanjutkan pekerjaan.

1. Daftarkan himpunan hak sebelum menerima pekerjaan. Ambil hak baca untuk setiap leluhur, hak sesuai operasi pada objek dan slot. Mutasi meliputi semua jalur terdampak. Sertakan parsial eksklusif. Periksa di dalam transaksi. Tolak bukti tak lengkap. Tidak ada peningkatan hak otomatis.
2. Jeda mempertahankan penanda. Saat pulih, cocokkan tepat semua hak privat dengan penanda. Pemilik yang sama hanya boleh melanjutkan setelah proses lama berhenti. Lepaskan secara atomik dengan bukti yang cocok setelah kebutuhan selesai. Ketidakpastian meminta tunggu, lokasi lain atau salin revisi stabil. Jangan kedaluwarsakan hak.
3. Pilih komponen tunggal di bawah akar lokal tepercaya. Tolak tautan pada tiap komponen. Periksa identitas nyata dan leluhur. Gunakan pencocokan konservatif tanpa membedakan kapitalisasi dan bentuk Unicode. Coba akhiran angka positif terkecil sebelum ekstensi. Hitung entri nyata dan slot terpesan dengan kunci sama. Batasi pencarian dan gagal aman. Bandingkan memakai bukti isi host. Simpan pilihan sebelum publikasi.
4. Saat publikasi, periksa kembali hak, sumber, induk dan slot. Gunakan pembuatan atomik tanpa timpa dari parsial terverifikasi pada volume sama. Host menjamin direktori stabil selama efek. Tanpa kontrol tersebut, tahan. Adapter lokal menolak timpa karena tidak membuktikan penggantian bersyarat. Jangan mengulang efek ambigu.

Identitas lokal berasal dari UUID volume dan nomor file. Bukti privat memuat metadata revisi dan identitas komponen jalur. Gunakan SHA256 sistem untuk kunci buram, pelipatan huruf dengan locale tetap dan dekomposisi Unicode. Worker memegang kendali atas pohon selama operasi. Gunakan transaksi penulis untuk memeriksa penanda sampai efek. Tahap privat siap berubah menjadi niat persisten sebelum efek. Niat yang ditemukan kembali memerlukan rekonsiliasi. Simpan generasi reservasi tetap selama satu kebutuhan, terpisah dari generasi eksekusi 0002.

## Build plan

1. AC-1, AC-2. Uji satu file nyata dengan dua proses dan restart, lalu perluas ke induk, parsial, kegagalan transaksi, versi dan balapan.
2. AC-3, AC-4. Uji kebijakan Blood dan jalur nyata pada direktori sementara privat. Matikan proses setelah pemilihan lalu uji publikasi normal dan slot yang direbut.

## Consequences

Kunci penulis menserialkan pendaftaran singkat. Pencocokan konservatif dapat menahan nama yang sebenarnya berbeda. Tidak ada migrasi produk. Untuk mundur, hentikan mutasi dan pertahankan penanda sampai pemilik merekonsiliasi.

## Follow-up

007 menangani salinan. 008 dan 009 mengikat jurnal privat dan siklus worker. 023 menangani penghapusan. 035 membuktikan dua paket riil.
