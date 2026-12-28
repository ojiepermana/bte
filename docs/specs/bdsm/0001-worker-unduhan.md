# 0001. Pemilik sesi unduhan BDSM

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Satu proses Blood menyimpan pekerjaan pengguna meski jendela ditutup. Saat membuka kembali aplikasi, Anda melihat keadaan terakhir yang tersimpan. Jika bukti pemulihan belum lengkap, aplikasi menahan perubahan.

## Context

Jendela contoh 005 menyimpan penanda lokal dan menampilkan simulasi. Dua jendela dapat dibuka bersamaan. Setelah proses mati, jeda manual, berkas kerja dan bukti yang masih dipakai harus tetap ada. Penyimpanan profil dapat membocorkan akses bila berisi tautan sementara.

## Requirements

Sebagai pengguna saya ingin membuka kembali pekerjaan yang sama, mengatur kapan worker hidup dan membersihkan riwayat tanpa kehilangan berkas.

* **AC-1** Peluncuran kedua memakai worker yang sama. Pesan dari pengguna, bentuk atau versi salah ditolak. Ketidakcocokan meminta paket kompatibel.
* **AC-2** Tutup UI mengikuti pilihan latar, keluar penuh menyimpan progres dan restart memulihkan jeda manual. Login OS hanya memulai worker atas izin.
* **AC-3** B02 membuktikan transaksi SQLite 3 tetap konsisten setelah penghentian paksa, dengan WAL terkendali, foreign keys aktif, transaksi singkat dan synchronous=FULL. Data dan berkas kerja privat.
* **AC-4** Cadangan konsisten mendahului migrasi. Jika migrasi gagal, mutasi berhenti sampai paket dan skema yang kompatibel pulih serta file, reservasi dan efek eksternal dicocokkan.
* **AC-5** BDSM hanya mengakses ruang kredensialnya sendiri di Keychain. Jika tak tersedia, gunakan sesi sementara atau login ulang. Telemetri eksternal mati secara bawaan. Pratinjau ekspor dan log bebas rahasia serta URL bertanda tangan. Hapus riwayat mempertahankan file dan bukti aktif.

## Options considered

* Proses dalam jendela mudah dibangun tetapi ikut mati saat jendela terakhir keluar.
* Soket Unix privat memungkinkan proses mandiri dengan pemeriksaan identitas OS. Host perlu mengelola kunci dan titik sambung usang.
* XPC mengelola siklus layanan tetapi memerlukan integrasi paket lebih awal.

## Decision

Gunakan worker Blood terpisah dengan adapter macOS di apps/bdsm. Blood mengendalikan siklus worker. C menyediakan operasi sistem melalui manifest BDSM. Database produk hanya dibuka worker. Pertahankan contoh 005 sebagai jalur uji terpisah.

## Rationale

Kunci eksklusif sepanjang hidup worker mencegah dua penulis saat dua peluncuran beradu. Pemisahan proses memberi pilihan latar tanpa menyimpan data produk dalam komponen bersama. SQLite sistem dan Keychain tidak memerlukan layanan jaringan.

## Feature design

**Data model sketch** Gunakan bdsm.sqlite berversi. Identitas lokal unik, relasi anak memakai kunci asing. Kolom wajib kecuali hubungan opsional atau nilai yang belum diketahui. Ikuti kelompok data BDSM §8.

| Data | Hubungan dan nilai |
|---|---|
| Pengaturan | Satu baris, latar dan login mati pada awalnya |
| Site, akun, tujuan | Domain, alias, mode, versi, kemampuan, referensi buram. Akun terikat Site. Pisahkan hak tujuan |
| Unduhan | ID, akun opsional, revisi, validator dan ukuran bila diketahui, representasi, berkas privat, status, jeda, versi, progres. Segmen unik menurut unduhan dan awal rentang |
| Hasil, aturan | Lokasi, volume, generasi dan sidik hasil. Evaluasi unik per hasil, generasi dan versi aturan |
| Rencana dan pekerjaan | Snapshot tetap, tujuan, versi, pemilik, batas penguasaan, percobaan, retry, bagian, referensi sesi, niat, bukti, reservasi dan pembersihan terkait |
| Riwayat | Waktu, sumber tersamarkan, ukuran bila diketahui, alias, lokasi, hasil dan alasan. Hapus hanya catatan tampilan |

**State transitions** Mulai → ambil kunci atau sambung → periksa skema dan bukti → siap atau tertahan. Pekerjaan antre atau aktif yang terputus kembali layak setelah pemeriksaan. Jeda manual bertahan sampai dilanjutkan eksplisit. Akses hilang menunggu akun yang sama. Niat tanpa hasil pasti tetap tertahan. Simpan keadaan dan versi bersama sebelum memberi balasan. Ulangi dengan nilai tujuan yang sama atau periksa versi untuk mencegah efek ganda.

**API surface dan Value sourcing** Semua perintah lokal memakai versi 1, jenis tertutup, panjang dibatasi, tenggat dan UID rekan dari kernel di kedua sisi. Tolak bingkai rusak sebelum efek. Jangan percayai UID dari isi pesan.

| Aksi | Masukan dan asal | Hasil dan sumber | Kegagalan |
|---|---|---|---|
| Sambung dan baca | Peluncuran desktop | PID worker, ringkasan pekerjaan dari snapshot tersimpan | Tidak cocok, tidak siap |
| Jeda dan lanjut | ID pilihan lokal, keadaan yang diinginkan | Status dan progres dari commit worker | Hilang atau tertahan |
| Pilihan dan tutup | Pilihan eksplisit pengguna, event jendela | Preferensi persisten. Latar aktif mempertahankan worker. Saat mati tawarkan keluar tertib. Keluar penuh menghentikan worker sesudah penyimpanan | Gagal simpan terlihat |
| Mulai saat login | Entri login macOS dan izin tersimpan | Mulai hanya bila dipilih, dapat dicabut | Tanpa izin berhenti |
| Akses | ID akun lokal dan rahasia dari pemilik akun melalui adapter internal | Status Keychain untuk layanan tetap khusus BDSM dan akun tersebut | Minta login ulang, catat putus akses tanpa rahasia |
| Pratinjau dan bersihkan | Permintaan pengguna | Hanya angka dan kode tetap dari worker. Hapus riwayat terpisah dari akses, parsial dan hasil | Tolak perubahan selama pemulihan |

**Key invariants** Gunakan akar privat stabil per UID, direktori 0700 dan berkas 0600. Tolak tautan dan pemilik salah. Kunci mendahului pembersihan soket dan pembukaan SQLite. Periksa mode WAL, foreign keys dan FULL pada koneksi. Batasi WAL dengan checkpoint dan batas jurnal. Jangan tunggu IPC atau operasi eksternal dalam transaksi.

Sebelum mengubah skema lama yang dikenali, buat cadangan privat dengan SQLite Backup API dan periksa integritas. Simpan penanda pemulihan tahan restart sebelum migrasi. Tolak skema asing. Pulihkan dengan paket kompatibel, cek integritas, relasi, pekerjaan tertunda, identitas berkas dan progres, seluruh hak sesuai 006 serta hasil efek terhadap bukti privat. Jangan membuat ulang hak hilang. Bila tidak dapat membuktikan kecocokan, tahan mutasi dan arahkan ke pemulihan. Jangan ulangi efek atau hapus otomatis.

**Security model** Pengguna OS lokal merupakan batas kepercayaan. Batasi masukan diagnostik dengan daftar nilai yang boleh muncul. Tanpa rahasia di argumen, log atau SQLite. Gunakan data sintetis dan akar privat terpisah untuk uji. Jangan mengubah login atau kredensial pengguna saat uji.

**Critical test scenarios dan keputusan batas**

* AC-1 dan AC-2. Profil baru kosong. Gunakan satu pekerjaan sintetis hanya di profil uji privat. Tampilkan ID, versi keadaan, status dan progres dari worker pada jendela Blood UI dengan pola kontrol berlabel 005. Klien menunggu sambungan hingga tenggat selama kunci dipegang. Bedakan belum siap dari versi salah. Hanya jendela terakhir menawarkan keluar saat latar mati. Keluar penuh berlaku global. Gunakan LaunchAgent milik pengguna dengan izin yang diperiksa kembali saat mulai. Uji di lokasi terisolasi.
* AC-3 dan AC-4. Migrasi dari versi 1 ke 2. Simpan cadangan v1 dan penanda di direktori privat produk. Jangan timpa cadangan saat mencoba kembali. Hapus penanda hanya setelah validasi selesai. Uji kematian setelah penanda, dalam transaksi dan setelah commit. Cocokkan identitas berkas dari perangkat dan inode, panjang serta sidik isi rentang tersimpan dengan bukti setelah flush. Cocokkan himpunan hak privat menurut pemilik dan generasi reservasi tetap dengan marker rights.sqlite milik 006. Naikkan generasi eksekusi saat pengambilalihan. Tahan niat eksternal sampai ada hasil pasti untuk versi yang sama. Tanpa adapter yang dapat membuktikannya, tetap tahan.
* AC-5. Simpan, periksa dan cabut akses hanya untuk ID akun bersangkutan. Pakai pemeriksaan tanpa dialog untuk uji. Jika pencabutan gagal jangan laporkan sukses. Hapus riwayat tampilan secara terpisah dan bandingkan berkas serta bukti sebelum dan sesudahnya.

## Build plan

1. Hubungkan satu jendela ke satu pekerjaan yang tersimpan. Buktikan PID sama saat dua klien bersamaan dan tolak pesan salah (AC-1, AC-3).
2. Terapkan pilihan latar, izin login, jeda dan keluar. Buka ulang jendela asli dan bandingkan keadaan (AC-2).
3. Lengkapi skema, cadangan dan pemeriksaan pemulihan. Matikan penulis di batas transaksi, periksa integritas dan WAL. Paksa migrasi gagal, ulangi dengan bukti hilang lalu lengkap (AC-3, AC-4).
4. Uji Keychain terisolasi atau login ulang, putus akun, masukan sensitif dan penghapusan riwayat dengan berkas serta bukti aktif (AC-5). Jalankan regresi kedua host.

## Consequences

Worker menserialkan perintah singkat. Keraguan pemulihan dapat menahan seluruh antrean. Untuk mundur, hentikan worker, simpan basis data beserta jurnal dan bukti, pulihkan cadangan konsisten bersama paket yang cocok lalu ulangi pencocokan sebelum mengizinkan perubahan.

## Follow-up

010 menyediakan URL nyata. 016 dan 019 melengkapi akun dan browser. 033 memeriksa distribusi, login di paket terpasang dan seluruh uji produk.
