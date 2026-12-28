# 0003. Izin koneksi lokal BTFS

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Anda dapat menyimpan pengaturan akses folder lokal dan melihat operasi yang berhasil diuji. Worker meminta persetujuan baru sebelum menulis ke produksi.

## Context

Panel 0002 menyimpan lokasi dan membuka satu salinan manual. Antrean 0001 memakai profil tetap dan akun terpisah. Keduanya harus menghormati batas akses meski pengguna membuka lokasi lewat pintu lain.

## Requirements

Sebagai pemilik lokasi saya ingin menguji akses tanpa mengubah file saya dan mencegah penggunaan izin lama.

* AC-1. Simpan alias, akun lokal, lingkungan, akar, hak dan versi. Buka ulang di lokasi yang masih sah. Tampilkan waktu, jangkauan, autentikasi, daftar, baca, tulis, lanjut, verifikasi dan pembersihan secara terpisah. Perubahan profil membatalkan hasil lama.
* AC-2. Tanpa izin eksplisit tidak ada objek uji. Dengan izin buat satu item unik, uji lanjut dan isi, bersihkan dan laporkan nama sisa serta langkah berikutnya bila gagal.
* AC-3. Putus akses menahan pekerjaan terkait. Hanya akun yang sama boleh tersambung kembali. Jangan pindahkan rencana lama.
* AC-4. Baca dari profil baca saja tetap berfungsi. Tolak semua mutasi padanya. Worker memeriksa irisan hak aktual dan profil pada panel, seret, lokasi tersimpan dan antrean lama. Identitas berubah atau hak tidak diketahui menahan operasi.
* AC-5. Produksi mulai baca saja, selalu ditandai, menolak FTP biasa dan memerlukan pratinjau baru serta konfirmasi alias dan jumlah yang tepat. Perubahan hak membatalkan izin. Tolak timpa dan hapus tanpa izin khusus dan hapus tanpa kehadiran pengguna.

## Options considered

1. Menyimpan hak per tab mudah dilakukan tetapi favorit bisa melewati aturan.
2. Mengikat hak ke akar fisik di worker perlu pemeriksaan tambahan tetapi melindungi semua tab.

## Decision

Gunakan pilihan kedua di host BTFS dengan SQLite sistem dan panel AppKit yang ada. Gunakan UID proses sebagai akun lokal. Tidak ada rahasia baru.

## Rationale

Hasil tes bersifat informatif. Sistem berkas menentukan kemampuan saat operasi berlangsung. Mengandalkan tes tulis sebagai syarat untuk menyalin justru memaksa pengguna membuat objek tambahan.

## Feature design

| Entitas | Kunci dan hubungan | Nilai |
|---|---|---|
| Revisi lokal | Akar dan versi unik, banyak versi per akar | Alias, UID, perangkat, inode, lingkungan biasa atau produksi, mode baca atau tulis, status tersambung, waktu. Wajib dan tidak berubah |
| Uji | Satu hasil per pemeriksaan pada versi tertentu | Waktu sistem, status per operasi dan nama sisa opsional |
| Salinan | Token 0002 | Tambahkan revisi kedua lokasi ke rencana tetap. Persetujuan hanya dalam memori |
| Antrean lama | Relasi 0001 | Pertahankan identitas akun, mode dan versi kedua koneksi serta lingkup simulasi |

Profil baru → baca saja → perubahan eksplisit dengan versi pembanding → versi baru. Putus → menunggu akun → sambung UID yang sama dan tinjau ulang. Jika akses hilang saat menyalin, pertahankan bagian dan jangan terbitkan. Setelah restart, periksa manual sesuai 0002.

| IPC panel v1, hanya UID sama | Masukan dan asal keluaran | Jika gagal |
|---|---|---|
| Koneksi dan simpan | Folder panel, alias dan pilihan pengguna, versi dari worker, identitas direktori dari deskriptor. Panel menunjukkan alias, akun, produksi dan mode | Tolak versi usang, akar bertumpuk, identitas asing, protokol selain lokal |
| Uji | Folder dan nama file biasa pilihan. Buka tanpa tautan, baca contoh. Status dari hasil operasi OS, belum diuji bila tanpa sampel. Tampilkan batas lokal | Laporkan tiap kegagalan terpisah |
| Uji tulis | Pratinjau satu item, token acak sekali pakai, persetujuan eksplisit dan di produksi alias serta jumlah 1. Buat eksklusif privat, tulis dua bagian pada offset berbeda, baca balik lalu hapus hanya item milik tes | Catat nama sebelum membuat. Jangan hapus pengganti. Jika ragu minta pemeriksaan manual |
| Tinjau dan konfirmasi | Rencana 0002, versi lokasi dan nilai yang diketik seperti uji tulis. Token maksimum lima menit, habis saat dipakai atau worker keluar | Tahan jika fakta material berubah atau izin kurang |
| Lanjut | ID pekerjaan dan izin dari database, akun dari 0001 | Tahan jika izin atau identitas tidak cocok |

Worker tunggal memeriksa akar dan leluhur fisik termasuk subfolder. Untuk lokasi tanpa profil pertahankan pemeriksaan lokal 0002. Larang mutasi yang tidak didukung termasuk timpa, hapus pengguna, pindah dan perubahan metadata sekalipun ada klaim izin dari klien. Pembersihan objek uji adalah bagian persetujuan interaktif itu saja. Koneksi jaringan termasuk host key baru atau berubah tidak dapat dipakai untuk menulis. Jangan catat path atau kunci di diagnostik. Simpan riwayat versi dan bukti dalam profil privat.

Pulihkan tab terakhir dari workspace 0002. Tahan daftar jika akun putus atau identitas berubah. Rencana membekukan versi saat pratinjau. Bandingkan dengan kebijakan aktif kedua akar sebelum memulai dan menerbitkan. Hitung satu file atau satu objek tes dari rencana worker. Ukur masa berlaku sejak pratinjau dengan jam monoton. Percobaan gagal menghabiskan token. Setelah interupsi uji tampilkan nama yang belum dipastikan bersih.

## Build plan

- [x] Tambah skema secara atomik dari v3, validasi katalog dan buktikan satu folder nyata dari panel ke hasil baca setelah restart (AC-1).
- [x] Uji tulis, sisa dan putus akun saat bekerja (AC-2, AC-3).
- [x] Hubungkan tinjauan dengan izin worker. Uji salin dari sumber baca saja, penolakan di subfolder, antrean lama, hak berubah, produksi dan token berulang (AC-4, AC-5).

## Consequences

Satu akar mempunyai satu kebijakan. Gunakan cadangan konsisten dan paket yang sesuai saat mundur setelah menghentikan worker. Pertahankan jurnal dan bagian yang belum diperiksa.

## Follow-up

Uji adapter jaringan setelah tersedia. Operasi file tambahan mengikuti 017. Uji produk penuh TF14 dan TF17 mengikuti pengiriman profil transfer dan notifikasi.
