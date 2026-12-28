# Uji kelayakan Mac

Dari root jalankan `python3 tests/macos/verify.py` pada Mac Apple Silicon dengan sesi grafis aktif, macOS 15+, Blood 0.0.23, Command Line Tools (Clang, Swift, otool), Python 3.9+ dan sqlite3. Build pertama memerlukan akses ke paket Blood terkunci. Amati dua peluncuran per aplikasi. Uji membaca metadata jendela berdasarkan PID tanpa menangkap gambar. Proses dihentikan setelah jendela muncul untuk menguji restart tanpa mengandalkan penyimpanan saat keluar.

Hanya gunakan folder uji kosong dan privat. Runner membuat dan membuangnya otomatis. Kedua program memakai nama relatif `bdsm.sqlite3` dan `btfs.sqlite3` khusus percobaan. Jangan arahkan ke data pengguna. Nilai awal 11 dan 22 diganti secara independen dengan 101 dan 202. File rusak harus ditolak tanpa perubahan. Akhiri pemeriksaan bila perintah gagal. Catat versi, perintah dan status keluar tanpa path pribadi.

## Batas native

* `apps/probe/read.c` memegang file sementara dan buffer lokal. Callback Blood menerima angka per nilai tanpa alamat pinjaman. Tidak ada antrean, utas tambahan atau pendaftaran callback yang tersisa setelah fungsi kembali. Data AB dan CD diperiksa di paket BTE. Batal setelah AB menghentikan iterasi sebelum CD. Uji ini tidak membuktikan penghentian saat panggilan sistem memblokir. Backend asinkron kelak perlu menunggu seluruh callback selesai sebelum melepas konteks.
* Tidak ada koneksi jaringan. Untuk HTTPS dan FTPS, wajibkan rantai sertifikat tepercaya dan kecocokan nama tujuan. Untuk SSH, periksa kunci host dan hentikan koneksi bila kunci tidak dipercaya atau berubah. Uji penolakan pada backend terpilih masih diperlukan. TLS dan kriptografi bawaan Blood dilarang pada jalur produksi. Periksa manifest, `package.lock`, `blood map --deps probe bte` dan `otool -L` sebelum mengubah dependensi.
* Blood 0.0.23 menyertakan LICENSE (MIT), THIRD-PARTY-NOTICES.md dan UNICODE-LICENSE.txt. Pertahankan pemberitahuan yang berlaku dan audit setiap dependensi yang ikut didistribusikan. SQLite ditautkan dari sistem. Belum ada keputusan menyertakan salinan SQLite atau pustaka jaringan. Verifikasi lisensi backend, arsitektur, dependensi dinamis, penandatanganan, notarisasi dan pemasangan bersih per produk sebelum rilis. Build pengembangan ini tidak menetapkan versi minimum pengguna.

## Daftar contoh dan aksesibilitas

Untuk menguji bagian desktop saja, jalankan `python3 tests/macos/desktop.py`. Runner membangun dua biner sementara dan memuat driver AppKit hanya dalam kedua proses uji. Biarkan ukuran jendela awal selama uji. Driver mengirim Tab dan Spasi ke antrean aplikasi, membaca pohon aksesibilitas dan menekan tombol melalui AX. Setiap host harus mencetak `AX complete`. Perintah `python3 tests/macos/verify.py` juga menjalankannya.

Untuk pemeriksaan manual di folder sementara privat, gunakan Tab dan Spasi untuk memulai contoh. Coba tema gelap, perbesar teks dan pilih Minim gerak. Gunakan Awal, Tengah, Akhir dan navigasi halaman atau Home, End, Page Up dan Page Down. Dengan VoiceOver periksa nama tombol, status dan baris terakhir. Tekan Jeda lalu Tutup. Simulasi tidak memindahkan file. Pengukuran B01 memakai worker sebenarnya pada tahap produk.

## Antrean worker BDSM (024)

Jalankan `python3 -B tests/macos/queue024.py` dari root di sesi uji. Runner membuat profil privat, server HTTP loopback dan pekerjaan tujuan sintetis. Sediakan waktu untuk lima retry nyata. Uji ini tidak mengirim file ke penyedia. Jalankan `python3 -B tests/macos/verify_dependencies.py` untuk kasus negatif graf dan pustaka, lalu `python3 -B tests/macos/verify.py` untuk memeriksa biner sebenarnya.

Worker menerima JSON pada stdin lewat `--control 0` saat tidak ada transfer berjalan. Misalnya, untuk profil uji privat yang sudah dibuat oleh runner, kirim satu objek berikut melalui `p.client('--control', '0', data=json.dumps(options).encode())`.

```json
{"downloads":3,"sends":2,"target":2,"zone":"Asia/Jakarta","opens":1320,"closes":360,"incoming":1048576,"file_in":524288,"outgoing":0,"file_out":0,"unmetered":1,"prefer":0}
```

Jam buka dan tutup pengiriman dihitung dalam menit sejak tengah malam setempat. Contoh ini membuka pukul 22.00 sampai sebelum 06.00. Angka sama membuka sepanjang hari. Laju dalam byte per detik, nol tanpa batas. Baca balik remote memotong anggaran masuk. `unmetered` menahan pengiriman pada jaringan berbayar dan `prefer` mendahulukan unduhan bila bernilai 1. Perubahan pengaturan mengembalikan batas koneksi host. Setiap perubahan hanya mengganti bidang yang dikirim.

Worker mencoba lagi GET aman saat menerima 429, 503, timeout atau putus sementara. Status antre menunggu tenggat, jaringan atau slot. Setelah lima retry, periksa sumber melalui Kelola. Untuk 401 atau 403, pulihkan akses dahulu. Sesudah restart masukkan kembali URL yang sama dan konfirmasi HTTP biasa. Bila revisi berubah atau aliran tunggal sudah menulis tanpa validator kuat, simpan parsial dan mulai unduhan terpisah.
