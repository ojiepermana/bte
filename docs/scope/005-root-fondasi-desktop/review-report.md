# Review, main, 2026-12-28

**Reviewed by**: review005, model sesuai catatan penugasan Leader (author on gpt-6.3-astra)
**Scope**: 10 berkas, main `bda67b430b84552316309458959be8e34927663b` vs origin/main `325a7531dba48b448d12cdb72c5178f1934fbcc4`
**Verdict**: Changes requested

## Summary

Kedua host memakai daftar virtual dan pembatas pembaruan yang sama. Pembesaran teks berisiko memotong label tindakan dan status saat pengguna mempersempit jendela. AC-2 perlu perbaikan dan uji ukuran sempit.

## Major

### 🟠 Label dan status terpotong saat jendela dipersempit, `shared/desktop/window.blood:63`

**Problem**: Fungsi `open` pada baris 132 memakai `ui.app.run`. Blood 0.0.23 membuka jendela standar yang dapat diubah ukurannya tanpa lebar minimum. Kedua bilah selalu memuat lima tombol dalam satu baris. Pada lebar 400 poin, sesudah padding 32 dan empat celah 8 poin, setiap tombol mendapat 67,2 poin. Sebagai pembanding, AppKit mengukur «Sebelumnya» sekitar 108 poin pada font sistem 20 poin. Ringkasan pada baris 79 juga harus muat dalam 368 poin dengan tinggi tetap 32 poin.

**Why it matters**: Pengguna yang memperbesar teks di jendela sempit dapat kehilangan label navigasi dan bagian akhir status. AC-2 mensyaratkan pembesaran tanpa memotong isi. Pengujian di `tests/macos/desktop.m:72` sampai baris 80 memeriksa nomor dan tinggi baris pada ukuran awal. Pohon aksesibilitas tetap bisa mengembalikan label lengkap meski teks di layar terpotong.

**Suggested fix**: Pertimbangkan batas minimum ukuran konten yang memuat teks terbesar atau tata letak yang menyesuaikan lebar. Bila bilah bertambah tinggi, hitung ulang ruang daftar. Uji kedua host dengan teks besar setelah jendela dipersempit. Periksa lebar dan tinggi teks terhadap ruang yang tersedia untuk label dan status terpanjang. Temuan ini masih terbuka.

## Minor

### 🟡 Pintasan navigasi belum diuji, `shared/desktop/window.blood:87`

**Problem**: Empat pemetaan Home, End, Page Up dan Page Down bisa hilang atau tertukar dan tes tetap lulus. Driver di `tests/macos/desktop.m:90` mengirim Tab dan Spasi lalu memakai aktivasi aksesibilitas untuk navigasi. Tes Scene memeriksa urutan Tab.

**Why it matters**: Pengguna keyboard yang mengikuti panduan Mac mengandalkan pemetaan ini saat angka berubah.

**Suggested fix**: Pertimbangkan mengirim keempat tombol saat simulasi aktif dan memeriksa nomor baris pertama serta terakhir sesudah setiap aksi. Temuan ini dapat ditangani bersama tes ukuran jendela.

## Strengths

* `shared/desktop/list.blood:4` menghitung batas tanpa menyiapkan 100.000 baris. Pengujian mencakup daftar kosong, irisan sebagian dan posisi terakhir setelah pembesaran.
* `shared/desktop/list.blood:33` membatasi waktu terbit tiap angka secara mandiri. Pengujian mempertahankan sampel terakhir setelah jeda.

## Test coverage

Saya meninjau seluruh diff dan isi sepuluh berkas. `git diff --check origin/main..HEAD` lulus. `blood test desktop` meluluskan empat tes, tiga dari cache. Bukti AppKit pada kedua host berasal dari [laporan pengembangan](development-report.md). Pemeriksaan ukuran sempit memakai perhitungan tata letak, kode Blood UI yang terkunci dan pengukuran teks AppKit. Saya belum mengamati jendela sempit secara langsung. B01 dengan worker tetap menjadi tanggung jawab produk.

# Review ulang, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol high (author on gpt-6.3-astra)
**Scope**: 12 berkas, main `26355f6da8c41db7d74af3601b0143768de51b67` terhadap origin/main `325a7531dba48b448d12cdb72c5178f1934fbcc4`
**Verdict**: Approve

## Ringkasan

Kedua temuan sebelumnya sudah ditangani. Batas konten 800 × 400 di `shared/desktop/window.blood:140` memberi ruang untuk label dan ringkasan pada ukuran teks 20 poin. Pengujian kedua host membuktikan keempat pintasan bekerja saat simulasi aktif.

## Kekuatan

* `tests/macos/desktop.m:81` membandingkan ukuran teks dengan bingkai sepuluh tombol dan ringkasan setelah ukuran jendela berubah. Pemeriksaan ini menutup [BUG-001](bugs/BUG-001.md).
* `tests/macos/desktop.m:121` mengirim Page Down, Page Up, End dan Home melalui antrean aplikasi. Driver memeriksa urutan baris dan fokus setelah tiap aksi.

## Cakupan pengujian

Saya meninjau seluruh perubahan dan isi 12 berkas. `git diff --check origin/main..HEAD` lulus. `blood test desktop` meluluskan empat tes, tiga dari cache. Tes mencakup kontras, urutan fokus, batas daftar dan waktu terbit tiap angka. Saya menjalankan `python3 tests/macos/desktop.py` di direktori sementara privat. BDSM dan BTFS mencetak `AX complete`. Saat teks besar dan ukuran minimum, kedua host menampilkan baris 5 sampai 8, 1 sampai 4, 99997 sampai 100000, lalu 1 sampai 4. Pengujian memakai API aksesibilitas AppKit. Pemeriksaan suara VoiceOver dan B01 dengan worker produk masih terpisah.
