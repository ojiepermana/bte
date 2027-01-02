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
