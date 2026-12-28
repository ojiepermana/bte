# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (penulis gpt-6.3-astra)
**Scope**: 16 berkas, main 8c5bb5a..f4c1deb, tugas files
**Verdict**: Changes requested

## Summary

Worker memegang revisi, urutan halaman dan persetujuan perubahan lokal. Saya menemukan batas waktu terlampaui pada halaman terakhir inventaris besar yang masih di bawah batas entri. Folder yang gagal dibaca juga muncul dua kali di panel.

## Major

### 🟠 Pemeriksaan akhir melampaui tenggat panel, `apps/btfs/inventory.m:141`

**Problem**: Setelah antrean habis, `stable` di baris 105–119 membuka ulang seluruh rantai direktori untuk tiap entri dalam satu permintaan. Batas 16 langkah per halaman hanya berlaku saat enumerasi. Saya membangun `btfs.main` dan memakai Profile, fixture serta request dari tests/macos pada pohon privat berisi satu file contoh dan 300 direktori berturut-turut bernama `a` dengan 9.000 file kosong di direktori terakhir. Sesudah halaman 637 memuat akumulasi 9.290 baris, halaman 638 habis waktu setelah 5,002 detik. Dua percobaan menghasilkan socket.timeout.

**Why it matters**: Panel memberi waktu tiga detik di `apps/btfs/worker.c:510`. Pengguna kehilangan jawaban akhir pada pohon stabil di bawah batas 9.999 entri. Panel menahan tindakan dan pencarian baru mengulang kegagalan yang sama. Worker tunggal juga menunda permintaan lain. AC-2 mensyaratkan hasil akhir yang bisa diperiksa dan spesifikasi 0004 membatasi pekerjaan tiap permintaan.

**Suggested fix**: Jadikan verifikasi akhir fase berhalaman dengan anggaran kerja per permintaan. Gunakan kembali deskriptor induk untuk saudara yang sedang diperiksa. Pertahankan status parsial, pilihan, pembatalan dan penolakan mutasi sampai seluruh revisi diperiksa. Uji pohon dalam melalui IPC dengan tenggat panel serta perubahan file ketika verifikasi berlangsung.

## Minor

### 🟡 Dua baris untuk satu folder yang gagal dibaca, `apps/btfs/inventory.m:153`

**Problem**: Saat menemukan folder, worker sudah mengirim baris berisi atribut. Jika pembukaan untuk rekursi gagal, ia mengirim baris baru dengan path yang sama dan hanya alasan. Panel menambahkan keduanya di `apps/btfs/inventory_ui.inc:70`. Pada profil sintetis, satu direktori mode 0100 menghasilkan dua baris identik pada kolom path, satu berjenis Folder dan satu tanpa jenis dengan alasan kegagalan.

**Why it matters**: Pemulihan pilihan berdasarkan path menyorot kedua baris. Pengguna melihat satu pilihan pada total dan dua baris terpilih. Uji exceptions menyusun kamus berdasarkan path sehingga duplikasi hilang dari pemeriksaan.

**Suggested fix**: Perbarui baris asli berdasarkan path dengan atribut dan alasan. Uji satu baris per path sebelum konversi ke kamus, termasuk kegagalan yang tiba pada halaman berikutnya.

## Strengths

- Worker mengikat persetujuan sekali pakai pada revisi objek dan profil, lalu memeriksa ulang leluhur dan reservasi selama transaksi penulis.
- Panel membandingkan revisi file pilihan dengan rencana Salin sebelum meminta persetujuan untuk subset parsial.

## Test coverage

Uji terkonfigurasi melalui test-preferences.json dan skrip macOS. Saya meninjau cakupan AC-1 sampai AC-4 di inventory.py serta panels_ui.m dan bukti pengembang di development-report.md. Uji tersebut mencakup filter, symlink, pembatalan, halaman lompat, jumlah unik, checksum, persetujuan produksi sintetis, perubahan izin, revisi dan reservasi sumber setelah worker dihentikan.

Saya menjalankan build serta pemeriksaan IPC tambahan pada direktori sementara privat di macOS arm64. Pemindaian nonrekursif selesai dan worker menahan penghapusan folder berisi file. Pohon 45 tingkat dengan 9.800 file kosong menyelesaikan halaman akhir dalam 0,856 detik. Dua kasus di atas perlu masuk regresi. Seluruh bukti tinjauan berasal dari berkas lokal sintetis.

# Review ulang, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol high (penulis gpt-6.3-astra)
**Scope**: 19 berkas, main 8c5bb5a..3679b00, tugas files
**Verdict**: Changes requested

## Summary

BUG-005 dan BUG-006 lulus uji ulang. Pemeriksaan revisi per halaman menyisakan satu kasus AC-2. Ketika pengguna mengubah file yang sudah diperiksa sebelum verifikasi berakhir, panel masih menerima inventaris lengkap.

## Major

### 🟠 Perubahan pada halaman yang sudah diperiksa luput dari verifikasi, `apps/btfs/inventory.m:128`

**Problem**: `checked` hanya bergerak maju. Saya menjalankan worker lokal pada profil sintetis yang bisa ditulis dengan 531 file dalam satu folder. Sesudah halaman 34 melaporkan `checking=1`, saya mengubah file pertama yang dikirim dari nol menjadi tujuh byte. Saya melanjutkan sampai halaman terakhir. Worker mengembalikan `complete=1` dengan alasan kosong dan memberi token tinjauan pembuatan folder. Perubahan isi file mempertahankan revisi direktori induk yang diperiksa pada halaman berikutnya.

**Why it matters**: AC-2 memerlukan status parsial bila isi berubah selama pemindaian. Panel menampilkan jumlah byte lama dan membuka pilihan seluruh hasil serta mutasi. Pemeriksaan perubahan pada objek sasaran sendiri tetap menahan penghapusan file yang berubah dalam percobaan ini.

**Suggested fix**: Lacak perubahan pohon sepanjang jeda antarhalaman verifikasi dengan bukti revisi atau pemantauan lokal yang mencakup penulisan isi file. Bila bukti terputus, tahan penyelesaian dan tampilkan alasan parsial. Pertahankan batas kerja per permintaan. Di `tests/macos/inventory.py:195`, simpan juga path pertama. Ubah file pertama dan terakhir dalam sesi terpisah setelah `checking` aktif, lalu periksa status parsial dan penolakan rencana baru.

## Strengths

- Perbaikan `54050c9` membatasi verifikasi per permintaan dan memakai kembali direktori induk untuk file yang berdekatan.
- Perbaikan `9070a4e` mengirim jenis folder dan hasil pembukaan dalam satu baris. Uji memeriksa keunikan path sebelum membuat kamus.

## Test coverage

`python3 tests/macos/inventory.py` keluar 0 pada macOS arm64. Pohon 300 tingkat dengan 9.301 entri selesai, waktu IPC terlama 0,060 detik. Folder dengan mode 0100 muncul sekali dengan jenis dan alasan. Uji juga meliputi filter, pilihan, penghentian, revisi file terakhir saat verifikasi, checksum, persetujuan, izin dan reservasi sesudah worker berhenti. Percobaan tambahan di atas menggunakan IPC lokal, profil sintetis dan direktori sementara privat.

# Review ketiga, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol high (penulis gpt-6.3-astra)
**Scope**: 20 berkas, main `8c5bb5a..9126b9a`, tugas files
**Verdict**: Approve

## Summary

BUG-005, BUG-006 dan BUG-007 lulus uji ulang. Peninjauan AC-1 sampai AC-4 pada pohon lokal stabil yang dikendalikan pengguna menghasilkan nol temuan Blocker, Major, Minor dan Nit. Kotak desain dan pengembangan pada scope 017 sudah dicentang.

## Strengths

- Di `apps/btfs/inventory.m:138` dan `apps/btfs/inventory.m:246`, worker memeriksa lagi seluruh revisi memakai deskriptor akar sebelum menyatakan hasil lengkap. Batas pemeriksaan 1,5 detik menghasilkan status parsial jika waktu habis.
- Di `apps/btfs/inventory.m:325`, worker memeriksa ulang leluhur, induk dan sasaran saat transaksi penulis registri masih aktif. Panel meninjau revisi satu file untuk subset Salin di `apps/btfs/panels.m:542`.

## Test coverage

`python3 tests/macos/inventory.py` keluar 0 pada macOS arm64. Untuk BUG-005, pohon 300 tingkat dengan 9.301 entri selesai dengan waktu IPC terlama 0,060 detik. Untuk BUG-006, folder mode 0100 muncul sekali dengan jenis dan alasan. Uji AppKit mencakup filter, jumlah unik, pembuatan folder, pilihan sesudah batal dan tinjauan subset Salin. Uji worker mencakup checksum, persetujuan khusus hapus, profil produksi sintetis, perubahan revisi dan reservasi aktif setelah interupsi.

Untuk BUG-007 saya menjalankan tiga sesi IPC tambahan pada 531 file. Halaman 34 memuat lima baris terakhir dan memulai verifikasi. Dalam sesi terpisah saya menulis tujuh byte ke file pertama dan terakhir saat verifikasi aktif. Pada kedua sesi, halaman 36 memberi alasan `Isi berubah`, status parsial dan penolakan token `mkdir`. Kontrol tanpa perubahan selesai pada halaman 36 dengan token tinjauan. Worker juga menahan rename dan hapus folder berisi file pada pemindaian nonrekursif serta menolak token hapus setelah restart. Semua percobaan memakai profil sintetis dan direktori sementara privat pada Mac lokal.
