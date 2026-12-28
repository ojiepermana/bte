# Uji penerimaan 010

Tester Sol medium menguji HEAD c3e4fcd3779ce1a3c195e3831b8259d5cf8b1b7a di macOS 27.3.1 arm64 dengan Blood 0.0.23 dan Python 3.9.6. Sumber aplikasi dan tes sama dengan bc73af7. Pengujian memakai profil sementara privat. Tidak ada kasus wajib yang dilewati.

| Perintah | Exit | Bukti |
|---|---|---|
| python3 tests/macos/download.py | 0 | AC-1 sampai AC-4 dan BUG-001 sampai BUG-006 di bawah |
| python3 tests/macos/worker.py | 0 | Enam peluncuran memakai satu PID, 400 transisi, migrasi v3, pemulihan jendela dan hak |
| python3 tools/check.py | 0 | Koordinator memeriksa empat target. 23 dari 23 tes inti lulus |
| python3 tests/macos/workspace.py | 0 | Koordinator menguji dua salinan bersih HEAD. Kesalahan sintaks sengaja pada tiga target terdeteksi, target independen tetap lulus |

* **AC-1**. [Driver AppKit](../../../tests/macos/download_ui.m) mengisi panel dan menekan tombol asli. Tiga masukan, satu salah dilewati, dua berkas masing masing 262144 byte cocok dengan sumber. Probe Python terpisah memeriksa GET kedua menunggu persetujuan duplikat. Nama baru, kategori, tag dan prioritas tersimpan.
* **AC-2**. [Runner](../../../tests/macos/download.py) membaca 2000 byte kerja saat GET aktif. Desktop menampilkan status selesai dan bukti SHA256. Tanpa persetujuan HTTP ditolak. TLS dengan sertifikat lokal tak tepercaya gagal. Server tujuan pengalihan menerima nol permintaan. Koordinator juga menjalankan probe Python terpisah terhadap https://example.com/ melalui worker yang dibangun dari HEAD. Status aktif menjadi selesai, 577 byte, SHA256 hasil baca ulang sama dengan artefak dan satu evaluasi.
* **AC-3**. Respons terputus, 206, checksum keliru, kegagalan tulis simulasi, segmen hilang dan penggantian isi tidak menghasilkan artefak terdaftar, evaluasi atau rencana. GET tanpa panjang berhasil. Pengujian verifikasi lambat tetap menerima status dan GET lain.
* **AC-4**. SIGKILL setelah verifikasi, rename, evaluasi dan pelepasan hak, masing masing dua restart, membuktikan satu evaluasi dan nol GET ulang. Pendaftaran terputus di kedua sisi commit, simulasi gagal commit, hak pekerjaan lama, slot direbut, registri hilang sementara, jeda, penolakan bagian yatim dan migrasi v2 terputus lulus. Hasil 32 MiB dapat dipilih selama GET kedua. Pengganti berukuran sama ditolak. Atribut karantina terbaca, penghapusan riwayat mempertahankan file.

Profil uji tidak membuka Finder. Pengujian memeriksa kontrol AX dan validasi pekerja sampai batas pemanggilan Finder. Kegagalan tulis memakai injeksi tanpa memenuhi disk pengguna. Tidak ada pengujian paket rilis, resume lintas versi sumber atau transfer jarak jauh.
