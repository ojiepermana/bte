# 0003. Daftar pekerjaan Blood UI

**Date**: 2026-12-28
**Status**: Proposed

## Summary

Kedua host membuka daftar contoh yang sama dalam Bahasa Indonesia. Pengguna dapat membaca perubahan, memilih tampilan dan menavigasi daftar panjang tanpa mouse.

## Context

Jendela uji hanya menampilkan penanda SQLite dan tombol Tutup. Pekerjaan produk belum tersedia. Membuat semua baris saat setiap sampel tiba akan membebani antarmuka dan mengganggu fokus.

## Requirements

Sebagai pengguna keyboard atau pembaca layar, saya ingin membuka aksi berlabel dan mengetahui status pekerjaan meski angka berubah.

* **AC-1** Kedua host menyediakan navigasi dan aksi berlabel Indonesia dengan fokus keyboard terlihat di kedua tema. Antarmuka aksesibilitas macOS mengungkap nama, peran, status dan aktivasi yang berfungsi.
* **AC-2** Kontras teks normal minimal 4,5 banding 1. Pembesaran teks menaikkan tinggi baris tanpa memotong isi. Mode minim gerak tidak memakai animasi. Status selalu berupa kata.
* **AC-3** Saat berpindah dari awal ke tengah dan akhir 100.000 entri, hanya baris yang beririsan dengan area daftar dirender, termasuk setelah pembesaran. Daftar kosong aman.
* **AC-4** Selama pembaruan, tiap pekerjaan menampilkan progres, laju dan ETA dengan jarak minimum masing masing 200, 500 dan 1.000 ms. Status penting langsung berubah tanpa membuka batas angka. Navigasi tetap bekerja.

## Options considered

* Daftar Blood UI dengan rentang terlihat menjaga ukuran tampilan sebanding dengan jendela. Perlu menguji batas piksel dan aksesibilitas (basis: BDSM §4).
* Daftar lengkap lebih sederhana untuk contoh SQLite kecil tetapi biaya render mengikuti jumlah pekerjaan (basis: B01).

## Decision

Gunakan komponen dalam desktop dengan model tampilan dalam memori, warna eksplisit, kontrol teks dan aksi Blood UI. Gunakan sumber desain dari PRD dan jendela yang ada. Uji antarmuka pembaca layar lewat AppKit pada jendela nyata (basis: scope 005, BTFS §3).

## Rationale

Pembaruan terpisah membatasi pergantian angka tanpa menunda kabar penting. Memakai API paket terkunci menjaga kedua host mandiri dan menghindari dependensi produk dalam BTE.

## Feature design

**Data model sketch** Satu sesi memiliki pilihan tema, ukuran teks, gerak dan posisi daftar. ID contoh unik berasal dari indeks stabil. Setiap pekerjaan aktif menyimpan status, nilai terbaru dan nilai terbit beserta waktu terbit per angka. Tidak ada kolom SQLite baru.

**API surface** Host memanggil desktop.open dengan judul, jalur dan nilai awal seperti sebelumnya. Kegagalan penyimpanan menghentikan pembukaan. Aksi lokal mengubah pilihan sesi, posisi atau simulasi. Tutup mengakhiri sesi.

**Value sourcing** Judul dari host, penanda dari SQLite, nama dari nomor urut. Tandai data sebagai contoh. Sumber lokal menghasilkan sampel progres persen, laju KiB per detik dan sisa detik untuk simulasi aktif. Waktu monoton menentukan penerbitan. Saat sampel datang simpan yang terakhir, terbitkan bila tenggat tercapai termasuk saat aliran berhenti. Status seperti Dijeda berlaku pada event yang sama. Timer monoton tetap hidup selama simulasi atau selama ada angka tertunda. Navigasi tidak mengatur ulang tenggat. Jangan memindai semua pekerjaan saat diam.

**Key invariants** Batasi rentang indeks pada jumlah entri dan hitung dari tinggi baris, posisi serta ruang tersedia. Rentang setengah terbuka memakai pembulatan ke bawah untuk awal dan ke atas untuk akhir. Tinggi 40 dan ruang 80 memberi dua baris pada posisi 0 dan tiga pada posisi 1. Jepit posisi setelah perubahan ukuran. Jaga identitas kontrol saat angka berubah. Jangan bergantung pada warna atau ikon saja.

**Security model** Hanya data contoh lokal. Kedua proses memakai file masing masing di folder sementara privat. Tes tidak meminta hak kendali aplikasi lain.

**Critical test scenarios** Periksa aksi keyboard dan aksesibilitas pada kedua host serta hitung rasio warna (AC-1, AC-2). Uji kosong, tepi, pembesaran dan perpindahan saat aktif (AC-3). Kirim rentetan sampel sebelum, tepat dan sesudah tenggat serta jeda di antaranya (AC-4).

## Build plan

1. Buktikan penanda lokal dan satu aksi berlabel pada jendela asli memakai pemanggilan AppKit dalam proses uji yang membaca pohon aksesibilitas dan mengaktifkan tombol, lalu periksa kedua host (AC-1).
2. Tambahkan pilihan tampilan dan daftar virtual dengan status tertulis (AC-2, AC-3).
3. Hubungkan simulasi ke pembatas waktu dan jalankan uji unit, jendela serta regresi workspace (AC-1 sampai AC-4).

## Consequences

Pilihan hilang saat keluar. Simulasi tidak membuktikan beban worker. Rollback mengembalikan komponen dan tes bersama tanpa migrasi.

## Follow-up

Ulangi B01 per produk dengan worker sebenarnya. Alur transfer, tata letak akhir produk dan uji rilis di luar 005.

## References

* Project sources. docs/scope/005-root-fondasi-desktop.md, docs/bdsm.md §4, docs/btfs.md §3 dan docs/bte.md B01.
* Practices & standards. Rasio luminans relatif WCAG.
