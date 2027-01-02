# 0008. Keputusan sumber per revisi

**Status**: In Progress

## Konteks dan pilihan

[BTE-016](../../bte.md) melindungi salinan terakhir. Keputusan per pekerjaan bisa menghapus sumber yang masih dijanjikan rencana lain. Memusatkan rencana kedua aplikasi juga membocorkan data privat. Pilihan untuk [023](../../scope/023-bte-keputusan-sumber.md) adalah agregasi per revisi dalam satu worker dan reservasi format 1 antarpemilik. Dua pemilik yang masih membaca saling menahan. Mereka tidak boleh saling melepaskan.

## Keputusan

* Host membekukan seluruh daftar rencana dan tujuan sebelum menerima pekerjaan. Satu identitas revisi mencakup volume, objek, slot, metadata dan isi. ID tujuan merujuk ke profil, operasi dan nama beku. Registrasi berikutnya membutuhkan agregasi ulang atau klaim baca tambahan. Tanpa kendali eksklusif yang bisa dibuktikan hanya Salin tersedia.
* Blood menghitung jumlah hasil sah terpisah dari izin hapus. Bukti harus terikat tujuan dan revisi. Status kendali 0005, termasuk jeda, batal dan permintaan simpan, tetap mengikat setelah rekonsiliasi. Salin perlu pelepasan eksplisit. Pelepasan terakhir tanpa permintaan hapus tetap menyimpan sumber.
* Untuk masing masing rencana ambil UTC milidetik terakhir yang terverifikasi dan tambahkan durasi positif untuk retensi. Pindahkan tanpa penundaan. Ambil maksimum lintas rencana. Waktu tak sah atau luapan menahan. Verifikasi ulang tidak menggeser tenggat.
* Host privat menyimpan niat sebelum efek dan hasil sesudahnya. Di bawah transaksi penulis 0003, periksa klaim lengkap, naikkan hak objek dan slot serta lindungi leluhur. Konflik membatalkan perubahan hak. Serialkan batal retensi dan retry dengan pemeriksaan versi serta wewenang. Saat tindakan, periksa ulang izin, identitas dan semua tujuan di bawah kendali stabil. Tanpa versi perlu pembacaan penuh yang cocok. Ketiadaan setelah crash tanpa tanda terima tetap ambigu. Jangan pernah mengirim dari jalur retry hapus.

## Rencana implementasi dan uji

Satu tugas source menghubungkan inti tanpa UI, probe dan referensi macOS privat. Mulai dengan satu file APFS dan satu hasil. Perluas ke banyak rencana dan proses, lalu gangguan SFTP dan S3. [Matriks penerimaan](../../scope/023-bte-keputusan-sumber.md#kualifikasi) menetapkan gate lokal dan batas tiap AC. Jalankan regresi 006, 007, 012, 015 dan 018, build semua target serta dua salinan HEAD. Tidak ada migrasi skema produk. Untuk mundur, hentikan pemanggil, tahan klaim dan rekonsiliasi niat sebelum pelepasan. Build produk tidak mengaktifkan eksekutor ini.

## Desain dan asal nilai

| Kebutuhan dan skenario kritis | Nilai dan asal |
|---|---|
| AC1, dua rencana berbeda | Daftar privat dari snapshot rencana, status dari jurnal kendali, hitungan dari bukti per tujuan |
| AC2, hilang balasan | Posisi dari bagian yang diakui server dan jurnal multipart 0007, bukti akhir dari pembacaan stabil |
| AC3, dua tenggat | Jam UTC host, waktu bukti awal dari jurnal, durasi dari kebijakan rencana |
| AC4, pengganti pada nama lama | LocalPath dan SHA256 dari pembacaan terkendali, izin dari host, versi terkini dari adapter |
| AC5, restart | Niat dan hasil dari jurnal privat, hak dari Reservations, hasil aktual dari sistem berkas |

Konsekuensinya, kehilangan jurnal atau klaim bisa memerlukan rekonsiliasi operator. Tidak ada pembersihan atas dasar waktu kedaluwarsa klaim.
