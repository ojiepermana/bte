# 023 · Pengembangan lokal

Dasar main 0dc2b69, rancangan [0008](../../specs/bte/0008-keputusan-sumber.md) pada 8bb8de5. Dua centang hanya untuk desain. Kualifikasi pada [matriks scope](../023-bte-keputusan-sumber.md#kualifikasi) tetap terbuka.

Leader Astra menulis inti Blood, probe dan referensi khusus build BTE_LOCAL_QUALIFICATION. Jurnal privat SQLite per batch menyimpan snapshot rencana, hasil, perintah, niat dan keputusan. Host memasok identitas rute beku, waktu UTC milidetik dan bukti stabil terkini. Registri format 1 hanya menyimpan klaim. Menambahkan rencana saat batch berjalan memerlukan klaim baca tersendiri. Tanpa kendali seluruh penulis, tawarkan Salin saja. Kedua produk tetap tanpa eksekutor hapus.

* Developer Astra high memeriksa `python3 tools/check.py`, `python3 -B tests/macos/source.py` dan `python3 -B tests/macos/control.py`. Semuanya keluar 0 dengan 41 tes inti saat itu. Reproduksi tambahan menemukan [BUG-001](bugs/BUG-001.md). Debugger Sol high memperbaikinya. Leader memverifikasi keempat pemulihan veto dan balapan pembatalan pada APFS. Uji 0005 tambahan membawa jumlah tes BTE ke 42/42.
* Uji `python3 -Bu tests/macos/source_network.py` memakai prefix [015](../../../tests/macos/servers/README.md) dengan Python 3.12 dan MINIO_BIN menunjuk MinIO RELEASE.2025-10-15T17-29-55Z. Server SFTP dan MinIO menerima data sintetis melalui loopback. Permintaan awal bucket mengembalikan 404 karena nama berkas ikut masuk URL. PUT eksplisit memperbaiki fixture. Uji kemudian keluar 0, satu unggahan SFTP dan satu versi S3 untuk setiap kasus. Pada 72 MiB dari 100 MiB, hasil 1/2 pulih menjadi 2/2. Jeda dan batal mempertahankan sumber saat respons hilang.
* Bukti akhir per AC dan regresi wajib diperiksa sesudah review. Tidak ada klaim layanan eksternal. Untuk mundur, hentikan pemanggil dan simpan jurnal bersama bukti klaim sampai rekonsiliasi.

## Perbaikan setelah review

Review Terra memblokir 13e5942 pada [BUG-002](bugs/BUG-002.md). Perubahan berikutnya memulihkan pembatalan setelah niat tersimpan. Uji integrasi juga menahan hapus ketika izin baca balik SFTP atau observasi versi MinIO tidak tersedia saat pemeriksaan akhir. Probe menolak versi tanpa observasi dari layanan loopback.
