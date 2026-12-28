# Review, main, 2026-12-28

**Reviewed by**: review011, gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 21 berkas, main 3db8712 terhadap 4c23baf
**Verdict**: Changes requested

## Summary

Worker membekukan rencana dan memeriksa ulang revisi sebelum publikasi eksklusif. Penentuan nama dalam simulasi melewatkan reservasi dan benturan huruf pada volume peka kapitalisasi. Pergantian tab dapat membuang posisi gulir terbaru dan jendela modal dapat terus tersambung ke proses pengganti.

## Major

### 🟠 Simulasi menawarkan nama yang sudah dipesan, `apps/btfs/copy.m:130`

**Problem**: Pencarian nama memakai `fstatat` saja. Ulangi skenario `tests/macos/panels.py:119` setelah nama pesaing dihapus. Marker slot masih ada, tetapi pratinjau mengembalikan token untuk nama itu. Setelah pengguna menyetujui, worker mencatat pekerjaan lalu gagal memesan. Pada APFS peka kapitalisasi, tujuan berisi `Contoh.bin` juga dianggap kosong untuk `contoh.bin`.

**Why it matters**: AC-3 menjanjikan jumlah konflik dan nama hasil sebelum persetujuan. Selama marker tersimpan, tinjauan ulang selalu menawarkan nama yang sama. Kontrak 006 menghitung entri dan slot terpesan dengan pelipatan huruf dan normalisasi Unicode yang sama.

**Suggested fix**: Gunakan tampilan baca saja atas reservasi yang sudah ada selama simulasi, tanpa membuat registri. Perhitungkan nama setara dan hak sumber lalu pilih nama bernomor kosong atau tahan tinjauan dengan alasan. Periksa ulang di bawah transaksi saat konfirmasi dan sebelum publikasi. Uji slot yang sudah dipesan, perubahan sesudah tinjauan dan benturan kapitalisasi pada volume peka huruf.

### 🟠 Posisi gulir terakhir hilang saat bertukar panel atau tab, `apps/btfs/panels.m:154`

**Problem**: `scrolled:` menunda pencatatan selama 150 ms. `swap` dan `switchTab` mengganti panel atau indeks lebih dulu lalu memanggil `render` yang membatalkan pencatatan tertunda. Gulir daftar panjang lalu segera tukar panel atau pindah tab sebelum jeda selesai. Tab semula kembali ke posisi tersimpan sebelumnya.

**Why it matters**: AC-1 mengharuskan posisi gulir mengikuti tab setelah tukar dan buka ulang. Uji native mengisi posisi awal lewat IPC dan hanya memeriksa nilainya positif sehingga kehilangan perubahan terakhir luput.

**Suggested fix**: Ambil posisi tab lama sebelum mengubah indeks atau menukar kedua panel. Simpan bersama perubahan navigasi dan batalkan notifikasi tertunda milik tata letak lama. Uji pengguliran nyata dan pertukaran pada putaran UI yang sama, lalu cocokkan posisi setelah buka ulang.

### 🟠 Panel tetap terbuka setelah keluar penuh dan dapat mengirim perubahan ke worker baru, `apps/btfs/worker.c:495`

**Problem**: `panel_exchange` melewati pemeriksaan PID sesi pada baris 259–280. Selama `apps/btfs/panels.m:458` menjalankan dialog modal, loop Blood tidak menerima status berhenti. Buka Dua panel dalam keadaan diam, pilih Keluar sepenuhnya dari jendela kedua lalu buka BTFS lagi. Timer jendela lama tetap meminta laci dari soket yang sama. Versi ruang kerja yang tetap cocok sesudah restart juga mengizinkan penyimpanan dari sesi lama.

**Why it matters**: Pemulihan AC-1 dan AC-4 harus memakai sesi yang dibuka pengguna. Jendela lama bisa mengubah pilihan sesi baru tanpa proses sambung ulang yang sudah diterapkan host 009.

**Suggested fix**: Pakai pemeriksaan PID dan tanda keluar yang sama untuk permintaan panel. Hentikan dialog saat keluar penuh dan tahan perubahan sampai sambungan baru serta pemuatan ulang berhasil bila worker berganti. Perluas uji dua jendela dan penggantian worker dengan Dua panel sedang terbuka.

## Minor

### 🟡 Tindakan Salin terkunci setelah riwayat navigasi memenuhi bingkai, `apps/btfs/copy.m:336`

**Problem**: Setiap navigasi menambahkan path lengkap ke riwayat. Setelah tata letak melewati 60.000 byte, simpan gagal. Pada `apps/btfs/panels.m:311` tombol dinonaktifkan dan keberhasilan simpan berikutnya tidak mengaktifkannya lagi.

**Why it matters**: Dalam sesi panjang, menutup tab besar dapat membuat penyimpanan berhasil kembali tetapi pratinjau tetap tidak tersedia sampai panel dibuka ulang.

**Suggested fix**: Batasi riwayat lama dengan menjaga lokasi dan indeks saat ini. Pulihkan tindakan setelah simpan tervalidasi berhasil. Uji tepat di batas ukuran dan setelah menutup tab.

## Strengths

- Penulisan per blok, pemeriksaan revisi sebelum publikasi dan rename eksklusif melindungi hasil ketika nama tujuan direbut.
- Uji native menutup tab saat worker tertahan lalu memeriksa byte tujuan. Uji penghentian proses memeriksa ketiadaan publikasi ulang.

## Test coverage

Tinjauan statis mencakup diff kumulatif dan pengujian pada 3db8712. Skenario konflik di atas berasal dari alur uji yang tersedia. Saya tidak menjalankan ulang pengujian dalam peran review hanya baca. Uji saat ini belum membuktikan nama simulasi saat slot sudah dipesan, posisi tepat setelah tukar cepat, pergantian worker saat panel terbuka serta pemulihan kontrol setelah ukuran ruang kerja berkurang.

# Review ulang, main, 2026-12-28

**Reviewed by**: review011b, gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 25 berkas, main ff830f1 terhadap 4c23baf
**Verdict**: Approve with nits

## Summary

Ketiga temuan mayor dan satu temuan minor pada 3db8712 sudah ditangani. Worker memeriksa entri setara dan reservasi, panel menyimpan posisi sebelum tata letak berubah dan koneksi lama ditolak sebelum pengiriman. Pemangkasan riwayat menjaga tab aktif dan aksi Salin pulih saat simpan kembali berhasil.

## Minor

### 🟡 Nama bernomor dapat melampaui batas volume, `apps/btfs/copy.m:169`

**Problem**: Jika kedua folder memiliki nama ASCII yang sama sepanjang 255 karakter pada volume dengan batas 255, akhiran angka membuat nama baru terlalu panjang. Pemeriksaan entri dan reservasi dapat meloloskannya sampai publikasi.

**Why it matters**: Pengguna bisa menyetujui nama yang mustahil diterbitkan. Worker baru mengetahui kegagalan setelah menulis dan membaca balik seluruh bagian.

**Suggested fix**: Periksa batas komponen volume tujuan saat simulasi dan konfirmasi. Tahan dengan alasan atau pilih nama yang muat sebelum menerbitkan token. Uji nama di batas dengan benturan.

### 🟡 Uji token berulang juga memakai versi lama, `tests/macos/panels.py:68`

**Problem**: Simpan setelah penutupan tab menaikkan versi ruang kerja, lalu uji mengirim ulang token dengan versi awal. Worker menolak versi sebelum memeriksa token.

**Why it matters**: Uji AC-4 tetap bisa lulus bila perlindungan token sekali pakai mengalami regresi.

**Suggested fix**: Ulangi konfirmasi setelah hasil terlihat dengan versi yang sama tanpa simpan di antaranya. Pastikan hanya satu pekerjaan dan satu hasil. Pertahankan uji penutupan tab terpisah.

## Strengths

- Simulasi membaca registri tanpa membuatnya. Worker memeriksa kembali hak dan nama di bawah transaksi sebelum publikasi.
- Driver native memeriksa posisi persis setelah tukar cepat dan buka ulang, serta menahan sesi lama terhadap worker pengganti.

## Test coverage

Tinjauan statis membandingkan diff kumulatif, implementasi dan skenario uji dengan AC-1 sampai AC-4. Bukti eksekusi macOS berasal dari laporan pengembangan. Saya memeriksa `git diff --check` dan membaca pengujian tanpa menjalankan ulang jendela. Uji menutup empat temuan terdahulu. Dua kasus tepi di atas masih perlu pengujian terarah.

# Review akhir, main, 2026-12-28

**Reviewed by**: Codex review011c (author on gpt-6.3-astra)
**Scope**: 26 berkas, main 099f10c terhadap 4c23baf
**Verdict**: Approve

## Summary

BUG-007 menutup kedua temuan minor pada ff830f1. Worker memeriksa panjang setiap calon nama tujuan sebelum menerbitkan token dan mengulangi pemeriksaan saat konfirmasi. Uji baru mengirim kembali token yang telah dipakai dengan versi ruang kerja yang sama.

## Strengths

- Pemeriksaan memakai panjang representasi nama dalam byte, batas direktori tujuan dan batas 255 byte dari kontrak 006.
- Uji memeriksa jumlah pekerjaan, jumlah entri tujuan dan kesamaan isi setelah konfirmasi kedua ditolak.

## Test coverage

Saya memeriksa perubahan kumulatif terhadap AC-1 hingga AC-4 serta selisih sejak ff830f1. `git diff --check 4c23baf..099f10c` lulus. Skenario `name_limit` menguji dua nama bernomor yang melampaui batas dan satu yang tepat di batas. Bukti eksekusi macOS berasal dari laporan pengembangan dan BUG-007. Tinjauan ini bersifat statis.
