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
