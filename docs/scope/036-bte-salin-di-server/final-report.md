# 036 · Integrasi salin server pada main

**Gate lokal lulus. AC5 tetap terbuka dan produksi belum diaktifkan.** Basis 4fede55c78a8a3c053104569ea6f3d72a0f7a50c menerima selisih 8e349c528a6571cfeb0dd0d44ba208049e50ad4b sampai e189be04ea42989b8320456b68b2da9c2d2637cc. [Riwayat serah terima](resume-report.md) mempertahankan keputusan yang dicentang, jurnal dan dua perbaikan terdahulu.

| Asal | Commit integrasi | Hasil |
|---|---|---|
| 03277d2 dan dokumen eae9317, e686a46, 28a530f, d384f34, e189be0 | a6d75a1 | [Spesifikasi 0014](../../specs/bte/0014-salin-server.md), baris 036 dan arsip laporan |
| eae9317 dan e686a46 | eab5165 | [Kode gabungan](development-report.md). 15 berkas identik, probe dan GCS mempertahankan perubahan main. Build staging memakai penyimpanan privat bersama |
| Review baru | 2ca91a0 | [Persetujuan Terra high](review-report.md) atas 28 berkas, independen dari penulis Astra dan Sol |
| Uji baru | 69ef31b | [AC1 sampai AC4 dan regresi](test-report.md). 55 tes inti, 61 tes workspace, dua klon bersih, restart kedua aplikasi dan fixture jaringan privat |

Leader Astra mengadopsi rancangan 036 tanpa mengulangnya. Developer Sol high, Reviewer Terra high dan Tester Sol medium merupakan subagent baru yang dikonfirmasi melalui metadata host. Sidik sumber pengembangan, review dan tes sama, yaitu c0c169a3d0f37abe72625c2724c1994f57e0ec95a3df25e8c367b57c5d3922c3. Sesudah eab5165 hanya laporan berubah. Setiap commit integrasi memakai Graphify dengan cache semantik, pemeriksaan hook dan pencocokan tree indeks. Pengawas menangani verifikasi remote dan push. Tidak ada merge atau PR.

Kombinasi MinIO lokal dengan UploadPartCopy dan CRC32C penuh tetap tidak tersedia. Keberhasilan pada fixture sintetis tidak berlaku untuk layanan nyata. Pertahankan izin salin dalam keadaan nonaktif sampai AC5 terbukti per layanan. Saat menghentikan operasi, simpan sumber serta jurnal dan periksa hasil sebelum tindakan baru. Jangan beralih ke jalur lokal tanpa izin baru.

---

## Arsip hasil pengembangan

# 036 · Salin di server

**Lulus untuk integrasi lokal.** [Scope 036](../036-bte-salin-di-server.md) tetap in-progress, 0/1. AC1 sampai AC4 pada [spesifikasi 0014](../../specs/bte/0014-salin-server.md) terbukti secara lokal. AC5 memerlukan layanan nyata. Produksi, pilihan UI BTFS, ekstensi SFTP, salin lintas profil dan perpindahan ke disk tetap tertutup.

## Hasil dan batas

Blood menentukan kapan mengirim, menahan atau mengadopsi hasil. Dua adapter memakai jurnal privat dan mengikat tujuan kosong ke operasi, profil, sumber dan revisi. Rewrite GCS dapat berlanjut dari token tervalidasi. S3 dibatasi pada sumber berversi yang muat dalam satu bagian tidak kosong sampai 5 GiB dan mendukung CRC32C penuh. Tidak ada transfer isi di jalur uji salin server.

Fixture sintetis membuktikan jalur sukses. MinIO lokal menolak UploadPartCopy dengan profil checksum ini. Jangan tawarkan kombinasi itu. Uji unggah multipart MinIO yang lulus memeriksa alur 018. Untuk AC5 uji setiap layanan dengan akun khusus, pembatasan biaya, versi, hak, kondisi tujuan, kegagalan dan bukti akhir sendiri. Kemampuan satu layanan tidak berlaku otomatis untuk yang lain.

## Riwayat lokal

Basis main 8e349c528a6571cfeb0dd0d44ba208049e50ad4b. Leader Astra menjalankan langkah utama. Setiap pekerja baru memakai mode subagent.

| Commit | Cakupan dan bukti |
|---|---|
| 03277d2 | Architect Astra memeriksa 018 dan 020. Leader menulis spesifikasi dan memperbarui indeks |
| eae9317 | Inti, probe, adapter dan fixture. Developer Sol menemukan [izin yang berubah](bugs/BUG-001.md). Debugger Sol mengikat hak salin pada permintaan aktual |
| e686a46 | Setelah dua temuan Terra, Developer Sol memeriksa kasus negatif. Debugger Sol memperbaiki [penerimaan bukti yang bertentangan](bugs/BUG-002.md) setelah restart |
| 28a530f | [Reviewer Terra baru menyetujui](review-report.md) 24 berkas terhadap basis. Metadata Codex mengonfirmasi Terra high terpisah dari penulis Astra dan Sol |
| d384f34 | [Tester Sol dan regresi Leader](test-report.md) pada sumber e686a46. Pemeriksaan runtime mencakup 49 tes inti, 55 tes workspace, dua klon HEAD, fixture privat dan transfer besar |

[Petunjuk pengembangan](development-report.md) memuat cara menjalankan probe. Untuk menghentikan penggunaan, nonaktifkan pemberian izin salin dan pertahankan sumber serta jurnal. Periksa efek atau sesi tertinggal dengan pemilik layanan sebelum pembersihan. Minta izin baru untuk jalur lokal. Tidak ada migrasi data produk.

Setiap commit melalui Graphify dengan cache semantik dan hook indeks. Penyerahan hanya lokal kepada pengawas untuk pemeriksaan remote dan push. Tidak ada PR, merge atau push dari sesi ini.
