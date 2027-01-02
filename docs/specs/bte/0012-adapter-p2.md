# 0012. Adapter mandiri untuk empat layanan P2

**Date**: 2027-01-02
**Status**: In Progress

## Summary

Konsumen tanpa UI dapat menguji satu layanan dengan profil sintetis. Tidak ada registrasi produksi. [Scope 053](../../scope/053-bte-adapter-tahap-akhir.md) menyimpan matriks hak dan kualifikasi akhir.

## Context

Kontrak 0001 mengikat rute. Ikuti 0004 untuk bukti, 0005 untuk batal dan 0007 untuk rekonsiliasi. Satu akun dapat membaca tanpa hak membuat objek. Nama dan isi yang sama dapat dimiliki operasi lain.

## Requirements

1. AC1. Periksa dasar penggunaan dan hak per aksi. Tolak profil asing, kedaluwarsa, akses tidak cukup dan layanan luar sebelum efek.
2. AC2. Daftar lengkap dalam batas lokal. Baca berkas menurut identitas dan revisi stabil, bandingkan seluruh byte dengan SHA256 sumber yang dibekukan. Tahan halaman tidak lengkap dan revisi berubah.
3. AC3. Buat objek baru dengan persetujuan dan proteksi konflik. Catat bukti baca balik. Isolasi perbedaan satu byte. Jangan tawarkan hapus, ganti, resume rentang atau salin di server.
4. AC4. Hentikan proses pada batas jurnal dan setelah efek. Pulihkan dua kali dengan satu penulis. Batal melarang efek baru dan pembersihan. Tanpa tanda terima yang terikat, tahan hasil meragukan. Periksa jumlah efek serta isolasi antarlayanan.

## Options considered

Menambah cabang di S3 akan mencampur sesi multipart dengan node MEGA. Mengganti adapter lama memaksa migrasi tanpa manfaat untuk 053. Adapter terpisah dapat menggunakan keputusan Blood yang ada sambil membatasi setiap jalur.

## Decision

Pilih Swift dan CryptoKit sistem dalam providers/p2 dengan transport lokal saja. Hubungkan probe ke fungsi integrity dan upload_step lewat probe.main. Pisahkan operasi SDK MEGA dari REST. **Implementation skills**: develop, test, check.

## Rationale

SDK MEGA memiliki tanggung jawab atas sesi dan enkripsi klien. Port node memungkinkan pengujian alur per handle dengan data sintetis tanpa mereplikasi protokol privat. Graph, Swift dan Box dapat diuji dengan server HTTP lokal. Tolak redirect tak dikenal dan jangan teruskan otorisasi ke URL sementara.

## Feature design

Profil memuat layanan, endpoint, akun, akar dan revisi. Host memasok hak bertanggal untuk daftar, baca, buat baru serta baca balik. Batasi ke ruang privat khusus berkas biasa kecil dengan nama ASCII sederhana. Tidak ada penemuan akun atau kredensial dari mesin. Koneksi HTTP hanya menuju IPv4 loopback pada port fixture.

Satu direktori privat per pekerjaan menyimpan jurnal atomik berversi, profil, nama, revisi sumber, ukuran, SHA256, niat, veto dan tanda terima opsional. Kunci penulis mencakup pemeriksaan sampai bukti tersimpan. Sebelum niat, periksa konflik dan hak. Sesudah niat, jangan ulangi pembuatan. Cocokkan tanda terima dengan daftar dan revisi sebelum serta sesudah baca balik. Simpan waktu UTC, metode, cakupan, algoritme, nilai harapan, observasi dan hasil. Kegagalan simpan menghentikan langkah berikutnya. Tanpa tanda terima, hanya penanda operasi tepercaya pada ruang eksklusif yang dapat menjadi bukti tambahan. Jika tidak ada bukti, pertahankan niat dan minta rekonsiliasi. Batal tidak menghapus hasil terdahulu.

## Build plan

Satu tugas adapters. Buktikan satu berkas kecil melalui loopback dan Blood, perluas matriks ke empat implementasi, lalu jalankan kasus negatif AC1 sampai AC4 pada proses terpisah. Periksa juga build tanpa flag kualifikasi, semua target dan dua salinan HEAD. Ulangi pada revisi terintegrasi setelah review.

## Consequences

Tidak ada migrasi atau dependensi baru. Untuk mundur hentikan pemanggilan, simpan jurnal dan periksa objek tersisa. Kualifikasi layanan dan keputusan produk tetap terpisah.
