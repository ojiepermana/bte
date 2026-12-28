# 0001. Pemulihan sesi file BTFS

**Date**: 2026-12-28
**Status**: Accepted

## Summary

Anda dapat menutup jendela dan kembali ke antrean yang sama. Worker memeriksa bukti sebelum mengizinkan perubahan. Menghapus riwayat tetap menyisakan file dan bukti yang dibutuhkan pekerjaan.

## Context

BTFS 005 hanya menampilkan contoh desktop. Menjalankan penulis dari tiap jendela bisa menggandakan pemulihan saat dua jendela terbuka serentak. BTFS §10 memerlukan pemisahan profil dan kemampuan membuka kembali sesi lokal tanpa layanan produk lain.

## Requirements

Sebagai pengguna saya ingin mengendalikan masa hidup aplikasi dan mempertahankan pekerjaan tanpa membuka lokasi privat lewat diagnostik.

* AC-1. Dua peluncuran berbagi satu PID penulis. Tolak UID, versi atau bentuk pesan yang salah sebelum melakukan perubahan.
* AC-2. Tutup terakhir mengikuti mode latar. Mulai saat login hanya dengan izin. Keluar penuh menyimpan progres, berhenti dan memulihkan jeda manual pada pembukaan berikutnya.
* AC-3. Koneksi, navigasi, simulasi, izin dan pekerjaan bertahan bersama dalam btfs.sqlite. B02 membuktikan transaksi singkat, WAL terkendali, foreign keys aktif dan synchronous=FULL saat proses dihentikan paksa.
* AC-4. Cadangan konsisten mendahului migrasi. Tahan mutasi sampai paket dan skema cocok, staging privat, reservasi dan efek eksternal dapat dicocokkan kembali.
* AC-5. Keychain terpisah per akun BTFS. Tanpa akses aman gunakan sesi sementara atau minta login ulang. Telemetri eksternal mati. Log dan pratinjau bebas rahasia dan path sensitif. Hapus riwayat mempertahankan profil, objek dan bukti aktif.

## Options considered

* Penulis di jendela paling sederhana tetapi tidak bertahan saat jendela keluar.
* Proses mandiri dengan soket Unix mendukung beberapa jendela. Host harus mengelola kunci dan batas waktu.
* XPC memudahkan peluncuran layanan tetapi bergantung pada integrasi paket yang menyusul di 034.

## Decision

Gunakan proses Blood BTFS dengan adapter lokal macOS, SQLite sistem, Keychain dan LaunchAgent. Terapkan pola proses 008 dalam paket BTFS sendiri. Gunakan format hak 006. Pertahankan jalur demonstrasi 005 untuk regresi.

## Rationale

Kunci eksklusif sejak sebelum membuka profil sampai sesudah checkpoint membatasi pemulihan ke satu proses. Pemisahan skema menjaga perubahan pada koneksi file tetap lokal. Pemeriksaan bukti menambah waktu startup tetapi mencegah pengulangan efek yang belum jelas.

## Feature design

**Data model sketch** Gunakan ID lokal unik dan foreign key untuk relasi. Kolom wajib kecuali nilai opsional berikut.

| Data | Hubungan dan batas |
|---|---|
| Preferensi | Satu baris untuk latar dan login, keduanya mati saat awal |
| Koneksi dan akun | Alias, lingkungan, batas akses, versi, kemampuan bertanggal, referensi acak unik per akun |
| Navigasi | Panel, tab, favorit, bookmark dan cache dengan lokasi, waktu dan kelengkapan per koneksi |
| Profil | Versi, snapshot kedua lokasi, simulasi dengan revisi dan lingkup, keputusan pengguna serta kedaluwarsa. Bekukan referensi antrean agar perubahan berikutnya tidak mengganti persetujuan |
| Transfer | Grup, revisi, akun opsional, status, alasan opsional, versi, generasi dan progres. Staging opsional dengan nama privat unik, perangkat, inode, panjang, pemegang hak dan status pembersihan. Rentang terverifikasi menyimpan SHA256 |
| Eksekusi | Objek lokal, rencana tetap dengan ID permintaan unik, tujuan berversi, pekerjaan per tujuan, pemilik, tenggat opsional, bagian, referensi sesi opsional, niat dan bukti, reservasi serta pembersihan |
| Riwayat | Peristiwa tersamarkan per file, keputusan, waktu dan hasil. Pisahkan dari jurnal versi dan bukti |

**State transitions** Ambil kunci atau sambung → validasi → siap atau pemulihan. Aktif yang terputus kembali antre dengan generasi baru setelah validasi. Jeda bertahan sampai pengguna melanjutkan. Akses yang hilang menunggu login akun yang sama. Pemulihan hanya menampilkan status dan mengizinkan keluar.

**API surface dan Value sourcing** Gunakan IPC v1 dengan satu pesan terbatas per koneksi, tenggat dan UID kernel yang sama pada kedua sisi. Tampilkan status dan kontrol Blood UI berlabel sesuai 005.

| Perintah | Masukan | Nilai dan asal | Kegagalan |
|---|---|---|---|
| open, status, next | ID pilihan opsional | PID proses, jumlah, ID, versi, status dan byte dari SQLite, satu item per balasan | Versi asing, belum siap |
| pause, resume | ID positif | Keadaan yang diminta setelah commit, pengulangan aman | Hilang, perlu login |
| background, login, close, quit | Pilihan 0 atau 1, event jendela | Preferensi tersimpan dan jumlah jendela. Tawarkan keluar saat jendela terakhir ditutup tanpa latar. Keluar penuh menghentikan penerimaan lalu checkpoint | Gagal simpan |
| save, access, disconnect | ID akun dan saat menyimpan 1 sampai 1024 byte dari stdin | Status akses dari Keychain atau memori worker | Akun hilang, pencabutan gagal |
| preview, clear | Tindakan pengguna | Ringkasan angka dan kode tetap dari worker, penghapusan hanya tabel riwayat | Mutasi tertahan |

**Key invariants** Transaksi tulis singkat tanpa menunggu IPC atau pemeriksaan file. WAL dengan checkpoint otomatis. Sebelum migrasi v1 ke v2 yang menambah jurnal versi, buat cadangan lewat SQLite Backup API, cek integritas dan simpan penanda tahan restart. Jangan timpa cadangan. Periksa katalog dan relasi, hitung byte unik dari rentang yang cocok, periksa identitas file serta hak pemilik dan generasi dalam registri 006. Jangan menghapus staging atau membuat hak otomatis. Tahan semua niat eksternal sampai ada adapter yang bisa membuktikan hasil. Lepaskan penanda hanya setelah sukses.

**Security model** Akar privat org.blood.btfs per UID, direktori 0700 dan file privat 0600. Tolak tautan. SQLite hanya menyimpan referensi staging dan kredensial. Jangan kirim isi lokasi atau kredensial ke log. Gunakan BTFS_TEST_ROOT untuk profil uji privat dengan login dan Keychain terisolasi.

**Critical test scenarios** Dua jendela dan pesan cacat (AC-1), tutup dan buka kembali sesudah jeda (AC-2), SIGKILL sebelum dan sesudah commit (AC-3), cadangan rusak, staging berubah, hak hilang dan efek ambigu (AC-4), sesi sementara, pratinjau dan penghapusan riwayat saat bukti masih aktif (AC-5).

**Keputusan pemulihan dan batas sesi**

* Profil baru kosong. Runner mengisi fixture lewat SQLite saat worker mati. Progres hanya berasal dari commit rentang setelah flush. Jika hitungan berbeda saat restart, tahan tanpa menimpa angka. Keluar melakukan checkpoint WAL.
* Satu jendela per PID dari soket, maksimum 64. Buka ulang mengganti slot yang sama, tutup tanpa slot ditolak. Buang PID mati saat buka atau tutup. UI menampilkan izin login tersimpan, bukan status proses LaunchAgent. Buat entri sebelum mengaktifkan izin eksplisit dan cabut izin sebelum menghapus entri. Periksa lagi saat login.
* Versi berasal dari manifest kontrak Blood dan katalog SQLite bawaan. Saat ada penanda, periksa cadangan v1 sebelum mengulang migrasi v1 atau memvalidasi v2. Cadangan hilang atau rusak menahan pemulihan. Akses akun hilang hanya menahan transfer terkait sampai login ulang setelah pemulihan.
* Kirim rahasia sebagai badan pesan save lewat soket privat. Jika Keychain gagal gunakan memori proses sampai keluar. Disconnect menonaktifkan akses lokal dan melaporkan kegagalan penghapusan kunci. Pencabutan di layanan remote di luar 009.

## Build plan

1. Hubungkan satu pekerjaan sintetis di profil privat sampai jendela dan klien kedua. Uji penolakan IPC (AC-1, AC-3).
2. Jalankan jeda, tutup, login dan keluar penuh serta restart (AC-2).
3. Lengkapi data sesi, pemulihan setelah penghentian paksa dan pemeriksaan hak per objek (AC-3, AC-4).
4. Buktikan pemisahan akun, pratinjau dan pembersihan riwayat, lalu regresi kedua host (AC-5).

## Consequences

Bukti yang meragukan menahan seluruh antrean. Untuk mundur, hentikan worker, pertahankan database beserta WAL, penanda, staging dan bukti. Pulihkan cadangan bersama paket yang kompatibel dan ulangi validasi sebelum menulis.

## Follow-up

011 membawa masukan antarpanel, 025 mengatur transfer staging nyata dan 034 serta 035 menguji paket terpasang dan isolasi lintas aplikasi.
