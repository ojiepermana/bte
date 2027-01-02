# 015 · Hasil tahap pengembangan lokal

**Lulus lokal, kualifikasi AC-1 terbuka.** Pengembangan hilir boleh menggunakan adapter dan fixture privat. Status 015 tetap in-progress dengan 0/3 fitur selesai. P0 tetap 37/81. Tidak ada aktivasi produksi, perubahan skema host, persetujuan rilis atau penutupan scope.

Leader Astra melanjutkan checkpoint dan jurnal dari arsip pada basis main 2eaed5b yang memuat 017 dan 024. Lihat [pemetaan riwayat dan prosedur operator](resume-report.md). Arsitek dan developer memakai subagent Astra. Sol meninjau putaran pertama dan menangani diagnosis. Setelah perbaikan oleh Astra dan Sol, Terra menyetujui [review independen](review-report.md). Penguji Sol menjalankan [13 perintah](test-report.md) pada 9d8a34d2e83c57439274c18ec9543c6f62305a2e. Perubahan sesudahnya hanya laporan dan centang verifikasi, uji serta review untuk fitur 2 dan 3.

## Hasil dan batas

| AC | Hasil lokal | Kualifikasi tersisa |
|---|---|---|
| 1 | Citra APFS melanjutkan unggah dan unduh. WebDAV menahan dua checkpoint 1 MiB tanpa mutasi saat lepas dan ketika identitas atau revisi berubah. Pekerjaan baru terpisah berhasil. | Operator memerlukan disk fisik eksternal dan NAS privat dengan hak eksklusif. Jalankan volumes.py dengan --external lalu --mounted sesuai [panduan](resume-report.md#cara-mengulang-ac-1). Periksa identitas, daftar, isi, checkpoint kedua arah, penahanan tanpa direktori pengganti serta baca balik setelah sambung. Jangan menandai lulus bila bukti berubah. |
| 2 | FTP biner, izin per revisi, lanjut per arah dan profil hanya baca lulus. | Tidak ada uji eksternal 015 yang ditunda. FTP tetap dibatasi ke nonproduksi. |
| 3 | FTPS menguji kanal kontrol dan data serta menolak CA, nama dan perlindungan yang tidak sesuai. | Bukti hanya untuk endpoint dan build yang diuji. |
| 4 | SFTP menolak perubahan kunci dan revisi. Batas tanpa kemajuan menghasilkan rekonsiliasi sambil membiarkan pekerjaan lain selesai. | Kepercayaan host dan kemampuan harus diperiksa pada setiap profil. |
| 5 | Enam transfer masing-masing 4.295.103.875 byte, pembatalan paralel dan nol handle aktif. | B03 aplikasi dan rilis tetap terpisah. |

Semua perintah penguji keluar 0, termasuk 35 uji Blood, kedua host, dua salinan workspace, inventaris 017 dan antrean 024. Jalankan WebDAV terpisah dari regresi host. [Riwayat pengembangan](development-report.md) mencatat percobaan awal yang gagal dan hasil pengulangan. Sintaks hdiutil lama memberi peringatan pada macOS ini. Graphify tidak menghasilkan simbol untuk 26 berkas sehingga review juga memeriksa diff sumber langsung.

## Riwayat integrasi main

| SHA | Tahap dan tugas | Berkas dan bukti |
|---|---|---|
| 8576c24 | Architect · design | Scope, indeks dan keputusan 0006 |
| 093eea9 | Develop · providers | Kebijakan dan uji Blood, adapter C dan Swift, probe macOS |
| 6ee4a40 | Develop · providers | Laporan pengembangan dan pemetaan arsip |
| bbde085 | Develop · providers | Server, probe, loopback dan review awal, [BUG-002](bugs/BUG-002.md) |
| d6f767f | Develop · providers | Fixture jaringan dua arah dan [BUG-003](bugs/BUG-003.md) |
| 0d7b110 | Develop · providers | Bukti perbaikan kedua temuan mayor dan satu minor |
| 9d8a34d | Review · providers | Persetujuan setelah pemeriksaan seluruh perubahan |
| 830d062 | Test · providers | Laporan penguji dan checklist parsial |

Gerbang lokal mencapai READY_FOR_PR. Tidak ada PR terbuka ke main saat pemeriksaan. Pengiriman melalui push biasa ke main tanpa merge. SHA publikasi diverifikasi terhadap origin/main oleh Leader dan disimpan dalam checkpoint terpisah dari Git.

Jika perlu menghentikan penggunaan, hentikan giliran baru, tunggu semua handle ditutup dan nonaktifkan profil. Simpan jurnal serta bagian untuk rekonsiliasi. Lanjutkan dari kualifikasi AC-1 pada dua perangkat uji sebelum menerima scope.
