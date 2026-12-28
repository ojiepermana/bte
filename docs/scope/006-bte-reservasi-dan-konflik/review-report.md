# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 10 files, main vs origin/main, 934d90f..7cc9089efbe40aa21af3874d312289fba876e3dd
**Verdict**: Blocked

## Summary
Penanda SQLite menjaga hak pembaca setelah proses berhenti. Publikasi memeriksa ulang nama beku dan menggunakan rename eksklusif. Validasi komponen masih dapat melewatkan pemisah jalur, pembandingan melewati hak baca dan bukti parsial menghalangi penulisan sesudah pemilihan nama.

## Blockers
### 🔴 Pemisah jalur dapat tergabung dengan tanda Unicode, `shared/macos/LocalPath.swift:23`
**Problem**: Validasi dan pemisahan pada baris 37 memakai Character Swift. Saya memeriksa dengan Swift bahwa untuk `"../\u{301}foo"`, contains("/") menghasilkan false dan split(separator: "/") memberi satu elemen. Sistem berkas tetap membaca byte 0x2f sebagai pemisah.
**Why it matters**: Komponen nama itu diterima di bawah out, tetapi target rename menunjuk saudara out. Penanda slot dan pemeriksaan direktori melindungi induk yang salah. Ini melanggar AC-4.
**Suggested fix**: Periksa byte pemisah pada nama dan pecah jalur pada byte pemisah sebelum validasi tiap komponen. Uji nama tersebut dan verifikasi penolakan sebelum pemilihan. Uji pula komponen yang diawali tanda gabung agar semua leluhur tetap diperiksa.

## Major
### 🟠 Revisi parsial dikunci sebelum penulisan, `shared/macos/Publication.swift:86`
**Problem**: select menyimpan ukuran, mtime dan ctime parsial. publish meminta kesamaan penuh dengan snapshot awal. Urutan PRD BTE §6 membekukan nama sebelum mengisi parsial. Menulis isi terverifikasi ke parsial kosong mengubah revisi tersebut.
**Why it matters**: Sesudah salinan sah, publikasi tertahan meskipun identitas objek, hak eksklusif, sumber dan slot tetap cocok. Semua kasus sukses dalam probe memakai parsial yang sudah berisi data akhir saat select.
**Suggested fix**: Pertahankan identitas objek, leluhur dan slot parsial saat seleksi. Ikat bukti revisi parsial pada verifikasi akhir di bawah kendali host dan periksa lagi sebelum efek. Uji seleksi dengan parsial kosong, restart, pengisian dan publikasi, serta penolakan objek parsial pengganti.

### 🟠 Perbandingan membaca objek eksklusif lewat alias, `shared/macos/Publication.swift:63`
**Problem**: Cabang compare hanya memeriksa slot tujuan. Hak sumber yang dibentuk pada baris 41 belum diperiksa karena register baru dijalankan pada jalur ready. Jika pemilik lain memegang hak eksklusif atas sumber atau objek tujuan melalui hard link berbeda, probe tetap memanggil contentsEqual.
**Why it matters**: Baca aktual melanggar eksklusivitas AC-1 dan dapat menghasilkan perbandingan saat isi masih berubah.
**Suggested fix**: Periksa hak baca atas sumber dan sasaran termasuk objek, leluhur dan slot di transaksi yang melindungi perbandingan. Tahan jika salah satu konflik. Uji pemilik eksklusif atas sumber dan alias tujuan lalu pastikan perbandingan diizinkan setelah pelepasan.

## Strengths
- Verifikasi bukti mencocokkan setiap hak dengan baris pemilik dan memeriksa sisa hak sebelum pelepasan.
- Uji perebutan slot saat pencatatan niat memeriksa isi pesaing serta menolak pengulangan otomatis.

## Test coverage
Tes Blood mencakup pembagian hak dan persetujuan revisi. Probe macOS menguji SIGKILL, pemulihan, balapan penulis, Unicode dan perubahan induk. Tiga kasus di atas belum tercakup pada SHA yang diperiksa. Saya meninjau hasil pengembangan dan memeriksa perilaku pemisah lewat Swift secara langsung.
