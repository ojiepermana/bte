# 0005. Lokasi dan objek BTFS

**Status** In Progress · [022](../../scope/022-btfs-lokasi-dan-objek.md)

## Keputusan

Pertahankan ruang kerja lokal 0002 dan izin 0003. Path absolut yang dipakai inventaris 0004 tidak bisa mewakili dua akun dengan key yang sama. Gunakan panel lokasi bertipe pada host kualifikasi macOS. Pisahkan API adapter dari tampilan. Jangan menggabungkan definisi Profile S3 dan GCS dalam satu modul. Gunakan adapter terpisah dan bukti 015, 018, 020. Tidak ada provider produksi yang didaftarkan. Penambahan adapter nyata menunggu gerbang per endpoint.

## Kontrak dan uji penerimaan

1. TF02, TF03, TF04. Pulihkan kedua sisi, tab, pasangan dan arah dari data navigasi saja. Ikat lokasi ke jenis, profil, akun, revisi, bucket dan prefix. Tukar panel tanpa mengganti akun. Tolak profil berubah dan jangan simpan sesi akses atau pekerjaan.
2. TF05, TF15. Mulai dari daftar bucket atau bucket yang diizinkan. Sambung halaman kosong jika masih ada token. Periksa urutan, sesi, batas prefix dan token berulang. Hasil parsial tidak memberi izin menulis. Identitas memakai byte key, jenis dan versi. Tampilkan detail sesuai hak. Jangan menebak folder dari ukuran atau garis miring. Perlihatkan konflik nama lokal, termasuk komponen induk, lalu minta pemetaan aman tanpa timpa.
3. TF10, TF15. Salin ke key baru tidak menghapus sumber. Tampilkan dampak hapus, tahan retensi dan dampak tak dikenal. Batasi pembatalan multipart pada catatan privat BTFS yang cocok dan belum memasuki finalisasi. Periksa revisi dan generasi saat bertindak. Respons hilang membutuhkan rekonsiliasi sebelum percobaan baru.
4. TF06, B03, B04. Untuk tiap profil, periksa daftar, hak baca dan tulis terpisah, batal, putus sambung dan dua arah dengan tepat satu sisi lokal untuk remote. Uji aliran di atas 4 GiB dan bandingkan isi. Biaya baca balik perlu izin. Jangan aktifkan resume berdasarkan jenis provider. Uji lokal memakai fixture terisolasi. Jalankan juga regresi kedua host dan dua salinan HEAD.

## Batas

Langkah pertama membuktikan daftar sampai pilihan dan salinan sintetis. Ulangi dengan adapter lokal yang tersedia. Bukti simulasi tidak memberi status layanan. Disk eksternal, NAS dan akun nyata tetap memerlukan kualifikasi sendiri. Tidak ada migrasi SQLite. Untuk mundur tutup host kualifikasi, pertahankan jurnal yang belum pasti dan gunakan paket sebelumnya. Transfer antarremote menunggu 027.
