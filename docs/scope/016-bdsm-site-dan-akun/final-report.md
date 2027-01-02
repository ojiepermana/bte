# 016 · Serah terima pengembangan lokal

**Pengembangan lokal lulus. Kualifikasi eksternal tertunda, 0/2 fitur.** Pengembangan hilir dapat menggunakan jalur lokal. Build biasa tetap menolak host dan kunci Dropbox. Tidak ada aktivasi produksi, PR atau merge. Target publikasi Git adalah main melalui push biasa setelah pemeriksaan akhir. Pencarian PR terbuka ke main tidak menemukan duplikat.

## Bukti

Astra memimpin integrasi di atas `9a62e8138b6756a6502f88faa8265d8e4664277e`. Desain yang sudah dicentang tetap berlaku. [Pemetaan arsip](resume-report.md) mempertahankan asal sepuluh commit. Subagent Developer Astra high dan Debugger Sol high menangani pemeriksaan dan perbaikan antrean. [Laporan pengembangan](development-report.md) merangkum riwayat perbaikan dan tindak lanjut review.

Subagent Terra high [menyetujui](review-report.md) revisi `26f52981ec43fd460e509825c1cb3c256fa15040` setelah dua putaran perbaikan cakupan. Subagent Tester Sol medium [menguji](test-report.md) revisi `0953b11d7f002fe35d8db43655f9b978c79962b9`. Model dan effort integrasi dikonfirmasi dari metadata host. Sidik sumber workflow `ed94e06ba0a2fee14baf0283ede8ea19e19ca63d7828dd778630e9364b0dac49` sama pada ketiga gate. Setelah review hanya laporan yang berubah.

Semua 13 perintah utama dan dua pemeriksaan tambahan lulus. Pemeriksaan terpisah `clang -fsyntax-only -fobjc-arc -DBDSM_DROPBOX_QUALIFICATION apps/bdsm/public.m` keluar 0 tanpa menjalankan layanan. Dua peringatan deprecasi SCNetworkReachability berasal dari admission.inc yang tidak berubah. Graphify tidak menghasilkan simbol untuk sebagian sumber native. Review memakai diff Git lengkap dan hasil eksekusi worker.

## Batas per kriteria

Ikuti [prosedur dan prasyarat](../016-bdsm-site-dan-akun.md#gate-pengembangan-lokal) serta [spec 0005](../../specs/bdsm/0005-site-dropbox.md). Gunakan build kualifikasi terpisah, akses baca saja dan data sintetis dalam kuota uji tanpa biaya.

| AC | Terbukti lokal | Masih wajib pada lingkungan resmi |
|---|---|---|
| 1 | Dua akun, panel, folder, cursor, pilihan tunggal dan jamak | Daftarkan callback aplikasi uji dan ulangi otorisasi browser dengan dua akun Dropbox uji. |
| 2 | Satu login untuk sepuluh pemeriksaan, putus aktif dan isolasi akun | Uji kedaluwarsa izin, pencabutan dan restart dalam profil OS serta Keychain uji. Periksa log dan ekspor. |
| 3 | Dari 78 GB sparse sintetis, tepat 22 GB lewat loopback dalam 20.981 rentang, hash sesuai | Unduh sendiri 78 GB awal dari objek resmi 100 GB. Putus dan lanjutkan sesudah izin kedaluwarsa. Cocokkan byte dan hash layanan. |
| 4 | Perubahan revisi menghasilkan nol permintaan isi. Respons 206 salah mempertahankan parsial | Ubah revisi resmi tanpa mengubah nama atau ukuran. Periksa permintaan, parsial dan pilihan versi terpisah. |

## Riwayat dan pemulihan

Repo utama, tugas site. Empat commit develop mencakup aplikasi, spec, catatan dan uji. Commit review dan test hanya memuat laporan. Semua commit mensyaratkan pembaruan Graphify, hook pre-commit dan kecocokan tree.

- `21cf3670e0ccdc5edcc1094dd8785ba2ac2a1745` feat(bdsm): integrasikan Site Manager dan pemulihan Dropbox dengan antrean skema 5
- `5175031a7ead4d36b18891a74dc5d5586c5f80d9` docs(scope): petakan arsip 016 dan bukti integrasi lokal
- `e71808fd3d9468e229ca0a2c864d1ae958beb091` test(bdsm): periksa halaman Dropbox dan penolakan rentang saat lanjut
- `26f52981ec43fd460e509825c1cb3c256fa15040` test(bdsm): buktikan verifikasi berkas kosong tanpa permintaan isi
- `0953b11d7f002fe35d8db43655f9b978c79962b9` docs(scope): catat persetujuan review independen 016
- `cb45501d45869a47c9f717bd4db33240858559a3` docs(scope): rekam uji integrasi 016 dan batas kualifikasi resmi

Pembacaan ulang file besar dapat memperlambat IPC. Bila perlu kembali ke skema 4, hentikan worker, pisahkan profil versi 5 bersama parsial dan registrinya, lalu pulihkan cadangan konsisten sebelum migrasi dengan biner sebelumnya. Jangan buka profil baru dengan worker lama.
