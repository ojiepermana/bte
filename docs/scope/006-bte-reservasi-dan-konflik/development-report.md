# Verifikasi 006 pada main

Astra menulis kode dan tes. Architect Astra memeriksa rancangan tanpa mengubah berkas. Satu tugas local mencakup kedua fitur karena reservasi slot dan pembekuan nama harus konsisten.

Pada 7537da7, `python3 tools/check.py bte` keluar 0 dengan 21 tes dan tanpa temuan lint. `python3 tests/macos/reservations.py` keluar 0. Swift dikompilasi dengan peringatan sebagai kesalahan. Setiap proses membuka SQLite dalam direktori sementara privat.

| Kriteria | Hasil pengamatan |
|---|---|
| AC-1 | Setelah SIGKILL, dua hak baca masih melindungi objek, alias dan induk. Setelah pelepasan terakhir permintaan eksklusif baru berhasil. Parsial dan induk tujuan tertahan. |
| AC-2 | Kesalahan penyimpanan membatalkan transaksi. Bukti yang tidak lengkap, pemilik dan generasi lain ditolak. Format asing menahan objek terkait. Tepat satu dari dua penulis berhasil. |
| AC-3 | Tanya, lewati, perbandingan isi dan penolakan timpa tidak membuat pekerjaan. Nama Unicode mendapat akhiran 2 lalu 3 untuk reservasi berikut. |
| AC-4 | Nama kedua tetap setelah restart. Slot direbut sebelum dan saat rename tetap berisi data pesaing. Tautan, keluar akar, induk pengganti, revisi berubah dan niat ambigu tidak menghasilkan publikasi. |

Adapter Swift menjalankan protokol referensi secara mandiri. Tes Blood menguji kontrak murni. Keduanya belum terhubung ke worker produk.

Developer Sol high mengulang kedua perintah pada 7537da7. Hasil sama, tanpa perubahan.

## Perbaikan setelah review

Pada 6651d9a, Leader dan Developer Sol medium mengulang kedua perintah di atas. Keduanya keluar 0. Seluruh 21 tes Blood dan keempat kelompok penerimaan macOS lulus. Lihat [pemisah Unicode](bugs/BUG-001.md), [pengisian parsial](bugs/BUG-002.md) dan [hak perbandingan](bugs/BUG-003.md). Setiap regresi gagal sebelum perubahan terkait dan lulus sesudahnya.

## Cakupan tambahan BUG-002

Review e96a2c0 meminta bukti negatif. Tanpa perubahan adapter, uji setelah SIGKILL kini menulis OTHER alih alih other. Inode dan ukuran cocok. Probe keluar 2, mempertahankan parsial dan tidak membuat niat atau tujuan. Setelah isi dikoreksi, publikasi memakai inode dan nama yang sama. Kedua perintah di atas keluar 0.
