# 0007. Satu publikasi per unggahan S3

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Setelah worker terhenti, Anda dapat melanjutkan bagian yang kurang. Jika balasan terakhir hilang, worker memeriksa objek yang sudah terbit sebelum memutuskan langkah berikutnya.

## Context

Scope 018 memperluas kontrak 0001, jurnal 0002, bukti 0004 dan kendali 0005 untuk satu tujuan BTE. Sesi dan niat harus pulih bersama. Produk mengaktifkan profil secara terpisah di 021 dan 022.

## Requirements

* AC-1. Konsumen dapat mendaftar objek dan membaca satu objek ke berkas lokal baru pada AWS S3, MinIO dan R2. Buktikan isi per layanan. Bedakan profil, kemampuan dan izin tiap endpoint.
* AC-2. B04 pada AWS dan MinIO membuktikan unggahan besar lintas restart. Periksa seluruh halaman dan kirim hanya nomor yang hilang. Tolak bagian asing, bukti berubah dan daftar tidak lengkap.
* AC-3. Konflik tidak menimpa objek. Bukti penuh yang cocok mengesahkan versi akhir. Satu byte berbeda mengisolasi hasil. Ukuran, ETag dan checksum komposit saja tidak mengesahkan isi.
* AC-4. Setelah balasan akhir hilang pada AWS dan MinIO, adopsi tepat sekali. Periksa isi HTTP 200. Hitung objek, versi dan panggilan finalisasi saat pemulihan berulang.
* AC-5. Bedakan terbukti, belum terjadi, konflik dan belum pasti untuk efek akhir termasuk rename dan hapus. Hanya ganti sesi yang hilang setelah bukti absen dan berhenti. Batal, izin hilang dan keraguan menahan mutasi serta pembersihan.

## Options considered

Memulai lagi sederhana tetapi bisa membuat versi kedua. AWS CRT dapat mengatur paralelisme tetapi memerlukan pembuktian kendali retry dan pengemasan baru. Permintaan tunggal lewat libcurl sistem memberi kendali langsung atas batas jurnal dengan biaya mengurai respons S3 sendiri.

## Decision

Pilih fungsi keputusan Blood murni dengan adapter referensi macOS di providers/s3. Pakai libcurl sistem untuk HTTP dan SigV4, layanan sistem untuk SHA256, serta penyimpanan privat host. **Implementation skills**: tidak ada tambahan.

## Rationale

Satu pemilik mengikat bukti bagian ke sesi yang sama sampai finalisasi. Menahan operasi yang tak diketahui lebih aman daripada memperkirakan keberhasilan dari waktu tunggu.

## Feature design

| Entitas | Kunci dan hubungan | Data wajib kecuali disebut opsional |
|---|---|---|
| Profil | Akun dan revisi profil, satu ke banyak pekerjaan | Origin, region, gaya alamat, bucket, hak, waktu observasi dan kedaluwarsa, kondisi final, versi, algoritme dan batas bagian yang diuji |
| Pekerjaan | UUID privat, satu nama beku per rute | Profil, key, revisi sumber, ukuran u64, SHA256 sumber, izin baca balik, status, veto batal, ID operasi unik dan sesi opsional |
| Bagian | Sesi dan nomor positif unik | Rentang setengah terbuka u64, ukuran, ETag pengakuan dan SHA256 bagian. Checksum server bila tersedia |
| Hasil | Paling banyak satu per niat | Nama, versi atau identitas stabil, waktu UTC, metode, cakupan, algoritme, nilai harapan, nilai teramati bila tersedia dan keputusan |

Satu penulis dengan kunci eksklusif melindungi jurnal format 1 per pekerjaan. Simpan atomik sebelum efek dan setelah setiap pengakuan. Format asing, kegagalan simpan atau perubahan pemilik menghentikan mutasi. Pertahankan bukti selama pemulihan masih diperlukan.

| Permintaan berizin | Masukan dan asal | Hasil dan kegagalan |
|---|---|---|
| GET ListObjectsV2 dan GET objek | Prefiks profil dan token halaman server | Daftar nama, tahan token berulang. Tulis berkas privat lalu terbitkan lokal secara eksklusif setelah memeriksa ukuran dan kestabilan |
| POST CreateMultipartUpload | Nama kosong, ID operasi dan revisi terkait isi sumber yang diperiksa | ID privat dari server. Tahan bila pembuatan belum pasti |
| GET ListParts dan PUT UploadPart | Sesi, marker berikut dari server, nomor, byte sumber beku | Cocokkan urutan, ukuran, ETag dan checksum yang tersedia. Tunggu halaman terakhir yang sah sebelum mengirim |
| POST CompleteMultipartUpload | Niat persisten, nomor berurutan dan ETag dari jurnal, If-None-Match: * | Wajib dukungan kondisi teruji. Periksa XML utuh, nama dan ETag. Syarat ditolak berarti konflik. Error dalam 200 atau respons terpotong menahan efek |
| HEAD lalu GET | Nama beku, versi dari server dan izin biaya host | Periksa metadata operasi, revisi, ukuran dan versi. Baca penuh dengan versi atau kondisi stabil, hitung SHA256, periksa lagi identitas terkini. Tanpa izin baca balik, tahan adopsi ambigu |

Alur normal ialah siap → sesi aktif → niat → pemeriksaan → hasil. Host memeriksa izin, veto, revisi dan kedaluwarsa sebelum mutasi. Gunakan bagian 8 MiB kecuali ekor, hanya bila profil mengizinkan. Hitung jumlah tanpa luapan. Tolak ukuran di luar kemampuan. Batasi memori per bagian. Periksa cakupan tepat dan isi sumber sebelum niat.

Jika ada niat, periksa tujuan dahulu. Hasil terbukti milik operasi ini dapat diadopsi sekali. Versi asing berarti konflik. Akses ditolak, identitas tidak stabil, operasi yang mungkin berjalan dan bukti lemah menahan retry. Hanya host dengan bukti independen bahwa operasi lama berhenti dan hasil pasti absen boleh melanjutkan sesi aktif setelah pencocokan lengkap. Jika server membuktikan sesi hilang, ikat sesi baru dan kosongkan seluruh bukti bagian lama dalam satu perubahan setelah memeriksa ulang prasyarat. Pertahankan pekerjaan dan nama. Jangan simpulkan berhenti dari 404 atau waktu saja. Prinsip yang sama berlaku pada bukti rename dan hapus di inti. Adapter tidak menghapus sumber atau objek.

Host meminjam kunci akses, rahasia dan token sementara opsional dari pemilik profil. Jangan gunakan akun bawaan. Lindungi ID sesi dengan penyimpanan privat host, tanpa argumen proses, log atau peristiwa. Validasi HTTPS dan nama host tanpa pengalihan. HTTP hanya untuk MinIO di loopback uji sintetis. Tampilkan hanya kode, jumlah dan tahap. Biaya baca balik penuh sebesar ukuran objek perlu izin eksplisit.

### Sumber bukti dan batas

Host memasok profil hasil uji per endpoint, termasuk jumlah maksimum sampai 10.000, rentang ukuran, dukungan kondisi dan checksum. Format 1 memakai berkas privat atomik yang disinkronkan sebelum penggantian. Kunci per pekerjaan dan syarat atomik pada nama melindungi dua penulis. Gunakan UUID acak sistem per percobaan publikasi dan simpan identitas sumber dari stat serta SHA256. Batasi buffer unggah ke satu bagian 8 MiB. Gunakan satu bagian panjang nol untuk berkas kosong hanya bila teruji. Simpan niat bagian sebelum PUT. Bila server memiliki bagian tanpa pengakuan lokal, tahan kecuali checksum penuh bagian dan niat cocok. Uji halaman satu bagian dengan sedikitnya tiga bagian dan uji besar 4 GiB ditambah satu byte.

Host uji menyediakan bucket berversi terisolasi tanpa penghapusan selama operasi, hak daftar versi, dan prefiks acak. Bandingkan semua versi dan penanda hapus untuk key persis sebelum dan sesudah. HTTP 412 berarti konflik. HTTP 409 meminta rekonsiliasi. Setelah niat final tanpa balasan, kedua layanan menahan hasil absen karena tidak menyediakan bukti berhenti melalui HEAD. Sebelum niat, kunci eksklusif dan jurnal tanpa pengiriman final membuktikan belum ada finalisasi. NoSuchUpload serta slot dan riwayat kosong di ruang terkendali memungkinkan penggantian. Setelah sukses normal tanpa izin baca, simpan hasil belum terverifikasi. Hasil terminal tidak memicu kirim lagi.

Untuk rename, host mengamati identitas asal dan tujuan di bawah reservasi. Asal hilang dan objek yang sama di tujuan membuktikan efek. Asal utuh dan tujuan kosong setelah operasi berhenti membuktikan belum terjadi. Kedua sisi berisi salinan menahan keputusan. Untuk hapus, butuh tanda terima terikat versi dan asal hilang. Asal utuh setelah berhenti berarti belum terjadi. Pengganti asing selalu konflik. Bukti lain belum pasti.

## Build plan

- [x] AC-1. Buktikan satu daftar dan baca nyata MinIO melalui konsumen tanpa UI. Uji nama lokal terisi dan akses ditolak.
- [x] AC-2, AC-3. Tambahkan kontrak, jurnal dan unggahan. Matikan proses setelah dua bagian, paksa halaman kecil, cocokkan nomor dan byte tersisa. Uji perubahan sumber dan konflik serentak.
- [x] AC-4, AC-5. Hilangkan balasan setelah efek, jalankan pemulihan dua kali, bandingkan versi. Uji XML gagal, batal, sesi hilang, bukti asing dan data rusak.
- [ ] Kualifikasi eksternal setelah tahap lokal. AC-1 hingga AC-5. Pisahkan hasil uji lokal dari matriks layanan sintetis. Jalankan daftar dan baca di ketiga layanan serta B04 pada AWS dan MinIO. Jalankan regresi workspace.

## Consequences

Baca balik menambah lalu lintas. Bukti yang kurang dapat memerlukan operator. Tidak ada migrasi produk. Untuk mundur hentikan adapter, pertahankan jurnal dan sesi, lalu rekonsiliasi semua niat sebelum mengganti pelaksana.

## Follow-up

Kualifikasi produk termasuk TF10 pada R2 tetap di gerbang BTFS. Keputusan sumber menunggu 023.
