# 038 · Pengembangan pada basis 023

Rancangan integrasi ca30726 mempertahankan [keputusan sumber 0008](../../specs/bte/0008-keputusan-sumber.md) dan menempatkan kontrak adapter di [0009](../../specs/bte/0009-adapter-p1.md). Sepuluh berkas dari c28d087, 4a68392 dan 2941532 sama persis dengan hasil akhir 2f0930c. Pemeriksaan `git diff --exit-code 2f0930c -- packages/bte/extra.blood packages/bte/extra_tests.blood providers/p1 tests/macos/p1` keluar 0. Tidak ada perubahan pada host atau jalur keputusan sumber. Hak cleanup 038 terbatas pada hasil milik sendiri dan tidak memberi izin menghapus sumber 023.

Astra memadukan sumber dan subagent pengembang Astra high memeriksa kompatibilitas, dependensi, isolasi serta hasil. `python3 tools/check.py` keluar 0 untuk empat target, dengan 43/43 tes inti. Matriks di bawah keluar 0 untuk tujuh jalur pada port dinamis. Sesi menyimpan venv dan Azurite terpisah di .blood/038. Uji jaringan 023 memakai prefix 015 tersendiri agar modul server tidak bercampur. [Laporan uji](test-report.md) memuat regresi gabungan.

Seluruh hasil lama di bawah ini tetap merujuk basis sebelumnya. Nomor dan tautan spesifikasi diselaraskan ke 0009.

---

## Bukti historis checkout 038 sebelum integrasi

# 038 · Pengembangan lokal

Astra menulis rancangan dan implementasi di sesi utama. Subagent arsitektur Astra memeriksa batas 018 dan akses langsung. Seluruh perintah berjalan dari checkout integrasi di main dengan baseline 0dc2b69. Rancangan 40c19ef menetapkan AC lokal dan kualifikasi akhir terpisah.

## Menjalankan adapter

Gunakan Python 3.12 dan Node dengan npm. Siapkan lingkungan privat di root checkout. Jangan arahkan ke data pengguna. Server menggunakan port dinamis, satu akun sintetis dan akar datar privat baru per pengujian.

```sh
umask 077
python3.12 -m venv .blood/038/venv
.blood/038/venv/bin/python -m pip install -r tests/macos/p1/requirements.txt
npm install --prefix .blood/038 --ignore-scripts --no-audit --no-fund azurite@3.35.0
PYTHONPATH=. .blood/038/venv/bin/python -Bu tests/macos/p1/matrix.py
```

Pemanggil lokal menggunakan Transfer dalam providers/p1/transfer.py seperti pada matrix.py. Buat profil lokal untuk satu origin, identitas akar dan sesi. Naikkan revisi jika server, akar atau hak berubah, termasuk saat port digunakan kembali. Setiap jurnal SQLite harus berada di direktori privat milik satu penulis. Pakai nama baru per niat, termasuk setelah penghapusan. Simpan jurnal ketika hasil belum pasti. Adapter transport tingkat rendah mengasumsikan otorisasi sudah diperiksa. Jangan mengeksposnya ke produk.

Batas fixture dua MiB, nama satu komponen ASCII maksimal 120 karakter, satu halaman lengkap dan satu penulis eksklusif. Profil ini sengaja tidak mendukung file kosong. SHA256 dihitung atas seluruh byte setelah baca balik. Lanjut baca memerlukan hash sumber yang sudah diketahui dan prefiks lokal. Hak verifikasi mencakup persetujuan biaya baca balik pada profil uji. Lanjut tulis menggunakan satu checkpoint. Tidak ada token akun nyata atau autentikasi layanan cloud. Hak yang dibuktikan di sini tidak dapat dipindahkan ke profil produksi.

## Batas layanan

* WebDAV memakai PROPFIND, GET bersyarat, PUT dengan If-None-Match dan DELETE bersyarat. SMB2 memakai share langsung dan pembuatan eksklusif. Dua layanan menggunakan baca balik dan hanya membersihkan keluaran bertanda terima di ruang eksklusif. Jangan membersihkan otomatis setelah putus.
* Drive memakai ID dan versi. OneDrive memakai ID dan eTag. Dropbox memakai rev dan komit add ketat. B2 memakai fileId, SHA1 unggahan dan baca balik SHA256. Akar Drive dan B2 harus eksklusif karena nama atau versi dapat bertambah. Azure memakai eTag, blok dan komit bersyarat.
* Hasil tanpa tanda terima tetap belum pasti walau nama dan byte cocok. Rekonsiliasi tidak menerbitkan ulang. Penanganan operator diperlukan untuk sisa staging yang tidak pasti. Tidak ada perubahan UI, izin aplikasi, konfigurasi sistem atau dependensi Blood.

Sumber kontrak tambahan mencakup [B2 upload](https://www.backblaze.com/apidocs/b2-upload-file), [B2 daftar](https://www.backblaze.com/apidocs/b2-list-file-names), [Dropbox](https://github.com/dropbox/dropbox-api-spec/blob/main/files.stone), [Drive daftar](https://developers.google.com/workspace/drive/api/reference/rest/v3/files/list) dan [Azurite](https://learn.microsoft.com/en-us/azure/storage/common/storage-connect-azurite). Lihat [0009](../../specs/bte/0009-adapter-p1.md) untuk referensi lainnya.

## Verifikasi

Matriks tujuh jalur keluar 0. Pada SMB2 dan DAV, proses anak menerima SIGKILL setelah pembuatan dan sebelum tanda terima dicatat. Dua pembukaan jurnal menahan hasil. Uji konflik langsung mempertahankan byte lama. Pada ketujuh jalur, uji menyisipkan kegagalan di batas transport setelah pengiriman dan sebelum mutasi untuk pesaing identik. Tidak ada pengiriman kedua saat rekonsiliasi.

* BUG-001. Pemeriksaan tujuan DFS oleh smbclient.rename gagal sebelum rename pada share Impacket. Upaya awal dihentikan karena menunggu izin socket. Sol xhigh memakai FileRenameInformation tanpa replace pada handle sumber untuk share datar tetap. Ulang Matrix.test_smb keluar 0.
* BUG-002. Azurite memberi eTag tanpa kutip pada daftar dan berkutip pada unggah. Sol high menyamakan bentuk dengan tetap menolak tag invalid. Ulang seluruh matriks keluar 0.
* Perintah python3 -B untuk tests/macos/control.py, reservations.py, local_copy.py dan s3.py dengan MINIO_BIN lokal keluar 0 berurutan. Dua percobaan awal terkena timeout proses pada salin lokal dan kompilasi Swift. Pengulangan memakai batas asli tanpa opsi file besar. MinIO memeriksa satu versi, konflik, putus dan checksum.
