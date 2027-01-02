# 0011. Kepemilikan tunggal eksekutor tanpa UI

**Status**: Accepted

## Keputusan

[052](../../scope/052-bte-eksekutor-tanpa-ui.md) memenuhi bagian konsumen BTE-024. Timeout tidak membuktikan penolakan. Sewa berbatas waktu bisa menghasilkan dua penulis setelah jaringan pulih. Gunakan satu keputusan rute permanen untuk setiap ID permintaan dalam ruang nama pengirim. Jangan mengalihkan pekerjaan lokal yang sudah mulai.

* Bekukan Request dari Plan 0001 dan ID agent positif yang dipilih host. Host menyimpan satu baris unik per ID dan membandingkan seluruh permintaan serta agent pada setiap retry. Di transaksi penulis, pilih klaim lokal permanen atau bekukan lokal sebelum pengiriman. Hanya keputusan kirim yang sudah commit boleh keluar ke agent terikat. Crash sebelum pengiriman juga aman untuk retry dengan identitas yang sama.
* Pisahkan jurnal pengirim dan agent. Pengirim membedakan siap, lokal, terkirim, belum pasti dan diterima. Tanpa bukti, termasuk bila pencarian kosong, tahan lokal. Jawaban persisten dari agent yang dituju harus cocok dengan permintaan lengkap. Baca sesudah commit. Setelah terbukti, putus kontak tidak menurunkan status atau versi hasil.
* Agent menerima hanya pesan dari jalur kirim beku, dengan identitas dan akses mandiri yang diperiksa host. Serialkan insert dan retry. Penerimaan memberi versi 1. Hanya agent tersebut dengan versi terkini dan akses yang masih sah boleh mencatat efek dan hasil. Untuk contoh Salin, tulis data sintetis dan hasil versi 2 dalam transaksi SQLite yang sama. Satu hasil per ID. Baca ulang hasil setelah restart. Efek eksternal tetap memerlukan jurnal 0002, kendali 0005 dan rekonsiliasi sebelum retry. Jangan membuka jalur hapus 0008.

## Batas dan pemulihan

Host menyediakan identitas terautentikasi, penyimpanan tahan restart, ID yang tidak digunakan ulang dan satu otoritas per jurnal. Bukti dari transport tidak tepercaya harus ditolak oleh host. Jangan merekonstruksi jurnal yang hilang dari timeout atau cadangan lama. Tahan pekerjaan untuk rekonsiliasi operator. Tidak ada migrasi produk. Untuk mundur, hentikan pengiriman dan pertahankan kedua jurnal. Akses, jaringan dan uji laptop fisik TF27 milik [059](../../scope/059-btfs-agent-jarak-jauh.md). Adapter P2 terpisah.

## Rencana implementasi dan penerimaan

Satu tugas executor menghubungkan keputusan Blood murni, probe tanpa UI dan host uji SQLite privat. Mulai dari satu salinan yang dibaca ulang. Jalankan uji Blood, probe lintas proses, regresi jurnal dan kendali, semua target serta dua salinan HEAD.

| AC | Masukan dan bukti yang harus diamati |
|---|---|
| AC1 | Klaim lokal bersaing dengan kirim. Satu jalur menang dan jalur lain tetap ditolak setelah restart |
| AC2 | Hilangkan balasan setelah commit. Cari ID yang sama. Tanpa bukti tetap beku, dengan bukti cocok tampilkan penerimaan persisten |
| AC3 | Tolak agent lain, perubahan rencana, akses tidak mandiri dan versi usang. Retry tidak menambah pekerjaan atau efek |
| AC4 | Hentikan pengirim. Dua pelaksana bersaing. Satu hasil cocok dengan sumber, dapat dipulihkan setelah tersambung. Kontak hilang dan bukti lama tidak membatalkan hasil |
