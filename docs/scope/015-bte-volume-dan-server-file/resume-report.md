# 015 · Melanjutkan AC-1

## Riwayat sebelum handoff

Arsitektur 61a36be dan 1f2ca36 tetap berlaku. Kebijakan inti 4126c83, server db64f57, volume 8edc9d0, simulasi jaringan 6030ac0 dan laporan b43a8c7 tersedia di main lokal. Tidak ada perubahan tertunda saat mulai. Riwayat origin/main sudah berbeda dan tetap terpisah sesuai arahan pengawas. BUG-001 selesai. Bukti AC-2 sampai AC-5 tetap di [laporan pengembangan](development-report.md).

AC-1 masih terbuka. Skrip lama tidak membuktikan pelepasan perangkat operator di tengah transfer dan dapat membuat direktori sebelum memeriksa profil. Pekerjaan lanjutan terbatas pada persiapan uji dua arah, pemeriksaan sebelum mutasi dan perlindungan pembersihan. Gate pengembangan tetap membutuhkan perangkat uji terisolasi. Tidak ada publikasi.

## Cara mengulang AC-1

Hanya gunakan disk eksternal fisik atau share NAS khusus uji dengan direktori privat yang sudah tersedia. Pastikan tidak ada penulis lain selama pengujian. Periksa identitas perangkat, server, share dan hak akses sebelum mulai serta setiap kali memasang ulang. Probe memakai label share sintetis dan sidik sumber mount. Autentikasi NAS tetap tanggung jawab operator. Jangan memakai perangkat pribadi atau produksi.

Dari root checkout pada macOS Apple Silicon, pilih satu perintah sesuai profil. Ganti contoh jalur dengan jalur absolut fisik, tanpa symlink. Jalankan dari disk lokal di luar volume uji.

```sh
python3 -B tests/macos/volumes.py --external /Volumes/DiskUji/privat
python3 -B tests/macos/volumes.py --mounted /Volumes/NASUji/privat
```

1. Setelah profil dikenali, ketik `READY` hanya jika lokasi terisolasi dan Anda memegang kendali eksklusif. Catat nama acak direktori uji. Skrip memeriksa ulang induk sebelum membuatnya.
2. Saat unggah berhenti pada 1 MiB, lepas volume dengan aman melalui macOS. Ketik `DETACH` selagi volume lepas. Tunggu hasil penolakan. Skrip memeriksa tabel mount, status jalur, jurnal dan berkas lokal sebelum serta sesudah percobaan lanjut.
3. Pada permintaan berikutnya, pasang volume yang sama di jalur semula. Periksa kembali identitas serta hak dan ketik `ATTACH`. Skrip mencocokkan volume, induk, direktori uji, objek dan isi sebelum melanjutkan. Perubahan identitas atau inode menahan operasi, termasuk pada NAS yang memberi inode baru.
4. Ulangi langkah 2 dan 3 untuk unduhan. Catat hasil per arah, ukuran, SHA256, jenis perangkat dan waktu tanpa menyertakan akun atau jalur privat. Hasil lengkap memerlukan kedua pesan penolakan saat lepas, dua verifikasi isi dan pesan akhir sukses.
5. Skrip tidak menjalankan perintah lepas atau pasang pada jalur operator. Setelah sukses, hanya berkas terverifikasi dan direktori uji kosong yang dihapus melalui deskriptor. Saat gagal atau dihentikan, jangan mencoba pembersihan otomatis. Periksa sisa pada volume asli dengan nama acak yang dicatat setelah identitas dan kepemilikan dikonfirmasi.

## Bukti lokal

* `python3 -B tests/macos/volume_operator.py` keluar 0 pada dua citra APFS privat. Callback uji menggantikan tindakan operator. Unggah dan unduh tertahan saat lepas lalu selesai setelah pasang ulang. SHA256 masing-masing `a9f7bf5ffac8d6d5a04e688fa57afb507148d53816f8282f5a2e077199e8ec0d`. Saat mount belum dilepas, skrip menolak lanjut. Symlink ditolak dan berkas pembanding pada citra pengganti tetap utuh.
* Kedua opsi CLI terhadap direktori biasa privat berhenti pada identifikasi sebelum penulisan. Daftar isi, mtime dan ctime direktori tidak berubah. `python3 -B tests/macos/volumes.py` tanpa opsi keluar 0 untuk regresi citra.
* Subagent Developer Astra high memeriksa jalur lama secara baca saja. Leader menulis dan menjalankan pengujian. Bukti lokal tidak mengesahkan disk eksternal fisik atau NAS. Langkah berikutnya masih pengujian operator pada dua perangkat terisolasi sebelum review dan pengujian akhir.

## Integrasi tahap lokal

Checkpoint dan jurnal 015 dipindahkan bersama setelah pelepasan pemilik pada urutan 27. Arsip c898f2b3c3f504ac843b46fe443ecad03237d5dc hanya dibaca. Basis bersama 8c5bb5a. Integrasi di main 2eaed5b mempertahankan 017 dan 024, termasuk hitungan 37/81. Nomor 0006 tersedia. Tidak ada migrasi atau perubahan manifest produk.

| Commit arsip | Hasil integrasi |
|---|---|
| 61a36be dan 1f2ca36 | 8576c24, spesifikasi dan batas gate lokal |
| 4126c83, db64f57, 8edc9d0 dan 6030ac0 | 093eea9, sumber dan uji identik |
| b43a8c7 | Indeks di 8576c24 dan riwayat bukti di commit laporan ini |
| c898f2b | Jalur operator di 093eea9 dan prosedur di laporan ini |

Arahan baru memisahkan bukti lokal dari uji peralatan. Setelah gate lokal lulus, konsumen dapat mengembangkan integrasi menggunakan fixture privat. Kualifikasi fisik AC-1, integrasi produk serta persetujuan rilis tetap terpisah. Tidak ada kemampuan produksi yang diaktifkan.
