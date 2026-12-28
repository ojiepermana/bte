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

# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 14 files, main vs origin/main, 934d90f..e96a2c0a5a656da14c4ffb6759d0684f8697b59b
**Verdict**: Changes requested

## Summary
Ketiga temuan pada 7cc9089 sudah diperbaiki. Pemisah diperiksa per byte, parsial dapat diisi sesudah restart dan kedua objek harus mengizinkan pembacaan saat dibandingkan. Uji regresi pengisian masih melewatkan penolakan isi yang salah pada objek yang benar.

## Major
### 🟠 Verifikasi isi negatif belum diuji, `tests/macos/reservations.py:106`
**Problem**: Kasus fill menulis byte yang sesuai. Kasus swap mengganti inode sehingga berhenti sebelum verifyContent pada `shared/macos/Publication.swift:113`. Kasus changed juga berhenti lebih dahulu karena revisi sumber berubah. Semua tes ini masih bisa lulus jika pemeriksaan isi dihapus.
**Why it matters**: Setelah BUG-002, ukuran dan waktu parsial memang boleh berubah. Pemeriksaan isi kini menjadi syarat penting untuk mencegah publikasi salinan rusak dengan identitas yang cocok.
**Suggested fix**: Setelah restart, isi parsial yang sama dengan byte salah berukuran sama. Pastikan publikasi tertahan, tujuan dan niat belum tercipta serta parsial tetap utuh. Kemudian isi dengan byte benar dan buktikan nama semula berhasil dipublikasikan.

## Strengths
- Perbandingan memeriksa hak baca sumber dan tujuan melalui alias selama transaksi penulis.
- Pembekuan memisahkan identitas parsial dari metadata sesudah pengisian dan memeriksa revisi lagi setelah verifikasi.

## Test coverage
Saya meninjau diff penuh, laporan pengembangan dan tes AC-1 sampai AC-4 secara statis. Regresi BUG-001 sampai BUG-003 sesuai dengan jalur perbaikannya. Laporan pengembangan mencatat 21 tes Blood dan empat kelompok probe macOS lulus pada 6651d9a. Cabang gagal verifikasi isi parsial memerlukan kasus tersendiri.

# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 14 files, main vs origin/main, 934d90f..f2c69fd1ecffbf282bab63c90cee8174a89ddeec
**Verdict**: Approve

## Summary
Keempat temuan dari dua tinjauan sebelumnya sudah ditangani. Pada jalur publikasi, verifikasi isi sekarang memiliki kasus penolakan dengan ukuran dan inode yang cocok. Pemilik dapat memperbaiki isi parsial dan melanjutkan dengan nama beku yang sama.

## Strengths
- Pemisahan jalur menurut byte menjaga cakupan hak atas leluhur saat komponen diawali tanda gabung.
- Pemeriksaan hak kedua objek melindungi pembandingan saat penulis menguasai salah satu alias.

## Test coverage
Saya meninjau diff penuh dan menelusuri AC-1 sampai AC-4 secara statis. Pada tests/macos/reservations.py baris 103–119, probe sesudah SIGKILL menolak OTHER untuk sumber other sebelum membuat niat atau tujuan. Tes memeriksa byte dan inode parsial lalu memastikan publikasi berhasil setelah koreksi pada inode itu. Laporan pengembangan mencatat hasil tes Blood dan probe macOS. Pemeriksaan git diff --check juga lulus.
