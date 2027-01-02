# 052 · Pengembangan eksekutor

Basis desain bea6f03 pada main. Leader Astra menulis kode dan uji. Developer Sol memeriksa secara terpisah. Fokus perubahan ada di packages/bte/executor.blood, uji di sampingnya, apps/probe dan tests/macos/executor.py.

## Bukti lokal

* `python3 tools/check.py` keluar 0. Sebanyak 44 uji inti lulus, lint bersih, build kedua host dan probe berhasil. Pemeriksaan awal mendeteksi pemindahan nilai row dalam uji. Kloning snapshot lama memperbaiki penggunaan ulang nilai tersebut.
* `python3 -B tests/macos/executor.py` keluar 0. AC1 memisahkan klaim lokal dan pengiriman. AC2 mematikan proses sebelum serta sesudah commit. AC3 menolak perubahan identitas, revisi, versi dan izin. AC4 menjalankan dua proses ketika basis data pengirim tidak tersedia. Satu proses menang, dua tujuan masing masing berisi ABCD dan sumber tetap ABCD.

## Cara menjalankan

Dari root gunakan perintah kedua untuk membangun probe dan menjalankan contoh lengkap dalam direktori privat sementara. Mode `probe executor` menerima sembilan bilangan di stdin. Urutannya ID, revisi, agent tujuan, indeks status pengirim, versi penerimaan, operasi, identitas pemanggil, versi yang diharapkan dan akses mandiri 0 atau 1. Lihat STATES dan konstanta operasi di runner. Nilai tersebut berasal dari fixture tepercaya. Jangan paparkan protokol uji sebagai kanal jaringan.

Host memegang transaksi sampai putusan Blood dan perubahan SQLite selesai. Pembacaan bukti memakai koneksi terpisah setelah commit. Satu ID mewakili satu rencana beku dengan dua tujuan tetap. Versi 2 berarti kedua salinan sudah ditulis secara atomik. Penyimpanan lain memerlukan rekonsiliasi per efek menurut 0002. Pengujian ini tidak mengaktifkan penghapusan produksi.

## Integrasi main pada d51e835

Kode inti, uji Blood, probe executor dan runner identik dengan arsip eb9a371. Pada apps/probe/main.blood hanya satu baris dispatch ditambahkan ke 8e349c5. Developer Sol high mengonfirmasi cabang source, gcs dan multipart tetap ada. Pemeriksaan `blood check probe` dan `git diff --cached --check` keluar 0. Pada pohon 922cd55f, `python3 -B tests/macos/executor.py` meluluskan empat AC dan `python3 tools/check.py` meluluskan 49 uji inti serta empat target, keduanya keluar 0. Spesifikasi 0011 dan jumlah 38/118 sudah diselaraskan dengan main.
