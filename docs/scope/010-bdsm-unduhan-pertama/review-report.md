# Review, main, 2026-12-28

**Reviewed by**: GPT-6 (author on gpt-6.3-astra)
**Scope**: 19 berkas, main 6360e09 terhadap 5fb21bc
**Verdict**: Blocked

## Summary

Worker menangani GET publik, pembuktian byte dan publikasi eksklusif sampai evaluasi lokal. Jalur restart setelah rename dan perbaikan BUG-001 memiliki uji konkret. Pendaftaran hak yang terputus dapat mengunci profil secara permanen, dan pemulihan sesudah kegagalan biasa masih menghambat unduhan lain.

## Blockers

### 🔴 Crash saat mendaftar meninggalkan hak privat tanpa penanda, `apps/bdsm/public.m:356`

**Problem**: Worker melakukan COMMIT ke profil sebelum COMMIT registri. Jika proses mati di antaranya atau COMMIT kedua gagal, profil sudah memuat pekerjaan aktif dan seluruh reservations, sedangkan registri menggulung balik marker. `receipt` pada baris 63 dan 126 lalu gagal di setiap restart.

**Why it matters**: `apps/bdsm/recovery.c:169` menahan semua mutasi profil, termasuk pekerjaan lain. Ini melanggar pemulihan pendaftaran 006 AC-2. Registry yang pulih kembali pun tetap tidak memiliki marker pekerjaan ini.

**Suggested fix**: Simpan fase pendaftaran privat yang bisa direkonsiliasi. Izinkan aliran hanya setelah bukti lengkap cocok. Jika marker kosong dan niat belum aktif, selesaikan penolakan pekerjaan secara aman tanpa membuat ulang hak. Uji penghentian di antara kedua commit serta kegagalan commit kedua, dengan dua restart dan satu pekerjaan terpisah.

## Major

### 🟠 Slot berubah mengunci seluruh profil sesudah restart, `apps/bdsm/public.m:170`

**Problem**: Saat nama final direbut selama unduhan, `public_rights` menolak dua nama yang hadir. `pump_public` menandai satu unduhan sebagai waiting, tetapi `recover_public` mengembalikan false untuk seluruh profil pada restart. Uji `tests/macos/download.py:160` justru mengharuskan recovery global untuk slot terisi.

**Why it matters**: File lama aman, namun BTE 006 AC-2 dan AC-4 meminta pekerjaan terpisah tetap berjalan dan hanya publikasi yang berbenturan ditahan. Pengguna harus memindahkan file lama supaya pekerjaan lain bisa dilanjutkan.

**Suggested fix**: Bedakan konflik tujuan dengan bukti kerja dan hak yang masih cocok dari kerusakan registri. Tahan pekerjaan yang berbenturan, pertahankan nama beku dan uji unduhan lain hingga selesai sesudah dua restart tanpa menyentuh file lama.

### 🟠 Jeda lalu restart menghasilkan tombol lanjut yang selalu gagal, `apps/bdsm/store.c:204`

**Problem**: `stop_public` membuang seluruh stream. Saat restart, `publish` pada baris 143 mempertahankan paused. UI tetap menawarkan Lanjutkan di `apps/bdsm/window.blood:132`, tetapi worker menolak karena `public_live` selalu false untuk pekerjaan itu. Unduhan aktif yang terputus dan respons gagal juga mempertahankan slot tanpa jalur penggantian.

**Why it matters**: Pengguna yang menutup aplikasi sesudah jeda kehilangan tindakan yang dapat dipakai untuk pekerjaan tersebut. Mengirim ulang URL dan nama yang sama sesudah konfirmasi duplikat tetap berbenturan dengan reservasi milik pekerjaan lama.

**Suggested fix**: Tampilkan alasan yang tersimpan dan tindakan mengunduh ulang secara eksplisit saat stream hilang. Pertahankan jeda manual dan parsial, minta sumber baru serta keputusan nama yang aman. Uji jeda saat GET lambat, restart, aksi pengguna dan nol GET otomatis.

### 🟠 Pemeriksaan isi memblokir semua pesan dan aliran, `apps/bdsm/public.m:122`

**Problem**: `ranges` membaca ulang seluruh unduhan, lalu `matches` pada baris 124 dan 137 membacanya dua kali lagi. Pemeriksaan terakhir berjalan di dalam kunci penulis registri bersama. Semuanya berlangsung sinkron di `pump_public`, sebelum `apps/bdsm/worker.c:155` menerima perintah.

**Why it matters**: Untuk file besar, status desktop melewati tenggat satu detik, jeda dan keluar dapat melewati lima detik, dan worker lain gagal mengambil kunci dengan batas 1,5 detik. Kontrak worker 0001 dan transaksi pendek 006 ikut terdampak.

**Suggested fix**: Pecah verifikasi menjadi langkah berbatas yang tetap melayani IPC. Gunakan ulang pembacaan rentang penuh untuk bukti sidik yang sama. Batasi kunci bersama pada pemeriksaan identitas dan efek eksklusif. Uji status serta pekerjaan independen selama pembacaan ulang yang diperlambat.

## Minor

### 🟡 Berkas kerja yatim pada penolakan sebelum mulai, `apps/bdsm/public.m:329`

**Problem**: Sesudah pembuatan eksklusif, beda volume, kegagalan konfigurasi curl dan konflik reservasi dapat keluar sebelum pekerjaan tersimpan. Dealloc hanya menutup descriptor.

**Why it matters**: Setiap percobaan untuk slot yang sedang dicadangkan dapat menambah berkas kosong permanen di work.

**Suggested fix**: Selama pendaftaran belum tersimpan, bersihkan berkas yang identitasnya masih cocok atau catat niat pembersihan yang tahan restart. Bandingkan isi direktori kerja sebelum dan sesudah penolakan.

## Strengths

- Rename eksklusif dan pemeriksaan rentang serta sidik melindungi file yang telah ada.
- Uji SIGKILL dan kegagalan registri sesudah evaluasi memeriksa jumlah GET, evaluasi dan pelepasan hak.

## Test coverage

Tinjauan statis mencakup diff terintegrasi dan laporan pengembangan. Runner macOS mencakup panel, loopback, TLS, kegagalan tulis, dua restart dan pelepasan ulang. Tambahkan skenario pendaftaran, konflik terisolasi, jeda nyata serta respons IPC selama verifikasi yang dijelaskan di atas. Runner migrasi juga belum menghentikan proses di titik `upgrade` untuk memeriksa cadangan v2 dan penanda menuju v3.

# Review kedua, main, 2026-12-28

**Reviewed by**: GPT-6 (author on gpt-6.3-astra)
**Scope**: 25 berkas, main e7687a3 terhadap 5fb21bc
**Verdict**: Changes requested

## Ringkasan

Pemeriksaan statis atas diff dan skenario regresi mengonfirmasi perbaikan BUG-001 sampai BUG-004 serta BUG-006. BUG-005 sudah tertangani selama verifikasi sesudah GET. Perintah Buka lokasi dari riwayat masih menghentikan layanan pesan saat membaca ulang file besar.

## Major

### 🟠 Buka lokasi menahan semua perintah sampai pembacaan selesai, `apps/bdsm/public.m:220`

**Masalah**: `reveal_public` memanggil `matches` atas seluruh panjang artefak di satu-satunya loop worker melalui `apps/bdsm/worker.c:464`. Uji `slow_verify` hanya memperlambat verifikasi aliran baru.

**Dampak**: Saat pembacaan melebihi lima detik, pemilih lokasi dapat terbuka setelah UI melaporkan gagal. Permintaan status jendela lain melewati tenggat satu detik di `apps/bdsm/worker.c:258`. Selama pembacaan, aliran lain juga berhenti diproses.

**Perbaikan**: Periksa identitas artefak yang tersimpan secara cepat untuk pemilihan lokasi di Finder sesuai AC-4. Bila seluruh isi perlu dibuktikan kembali, kerjakan bertahap sambil tetap melayani IPC. Uji pemilihan lokasi hasil besar bersamaan dengan status dan GET lain.

## Kekuatan

- Rekonsiliasi dua fase menyelesaikan pendaftaran dan pelepasan sebelum mencocokkan seluruh registri. Uji memeriksa hak pemilik terdahulu sesudah dua restart.
- Uji konflik tujuan memeriksa isi file pesaing dan penyelesaian unduhan independen. Uji jeda mempertahankan 1000 byte tanpa GET otomatis serta mendeteksi berkas kerja tambahan.

## Cakupan uji

Tinjauan ini memeriksa kode, runner dan laporan pengembangan. Runner meliputi putus saat migrasi v2, kegagalan commit kedua, SIGKILL di sekitar publikasi dan pelepasan, serta verifikasi bertahap. Pengujian Buka lokasi saat ini memakai file 262144 byte dan menguji penghapusan riwayat.

# Tinjauan ketiga, main, 2026-12-28

**Peninjau** GPT-6 melalui subagen terpisah. Penulis memakai gpt-6.3-astra. Keduanya masih satu keluarga model.

**Cakupan** 25 berkas, main `bc73af7` terhadap `5fb21bc`

**Putusan** Disetujui dengan catatan kecil (Approve with nits)

## Ringkasan

Perbaikan BUG-005 di `apps/bdsm/public.m:210` menghapus pembacaan seluruh isi saat memilih lokasi. Worker mencocokkan generasi selesai, riwayat, perangkat, inode, panjang, pemilik dan jumlah tautan sebelum meminta Finder memilih berkas. Pembuktian isi sebelum publikasi tetap berjalan bertahap. Tinjauan AC-1 sampai AC-4 dan perbaikan BUG-001 sampai BUG-006 tidak menemukan penghambat tersisa.

## Temuan kecil

### 🟡 Uji Buka lokasi belum mengukur waktu respons status, `tests/macos/download.py:299`

**Masalah** Uji menunggu balasan Buka lokasi sebelum meminta status. Status aktif hanya membuktikan bahwa GET kedua masih berlangsung sesudah permintaan pertama.

**Dampak** Pembacaan sinkron yang kembali masuk dapat lolos pada mesin yang membaca 32 MiB dengan cepat. Uji juga dapat lolos saat layanan sempat melampaui tenggat satu detik untuk jendela.

**Saran** Masukkan probe serentak dari laporan pengembangan ke runner. Ukur waktu balasan status saat Buka lokasi berlangsung dan periksa tenggat jendela. Pertahankan pemeriksaan file pengganti.

## Kekuatan

* Fase pendaftaran dan pelepasan hak dipulihkan sebelum pencocokan global. Uji dua restart membandingkan seluruh hak milik unduhan sebelumnya.
* Konflik slot mempertahankan berkas pesaing dan mengizinkan unduhan lain selesai. Jeda yang kehilangan aliran menawarkan unduhan baru serta mempertahankan bagian lama.

## Cakupan uji

Tinjauan statis ini memeriksa diff, kode, spesifikasi, runner dan laporan pengembangan. Runner menguji panel tiga baris, GET nyata, respons gagal, bukti penerbit, migrasi v2, penghentian proses di batas commit dan satu evaluasi tanpa rencana. Laporan pengembangan mencatat tiga probe Buka lokasi dan status selama GET kedua dengan waktu 74,85 hingga 132,08 ms. Profil uji melewati pemilihan visual Finder.

## Konfirmasi model oleh koordinator

Identitas generik GPT-6 yang dilaporkan sendiri oleh subagent di atas tidak membedakan keluarga pada kebijakan routing. Catatan turn_context Codex untuk ketiga peninjau menunjukkan gpt-6.2-sol high. Penulis sumber adalah gpt-6.3-astra. Workflow mencatat tiga observasi Sol, independen dari Astra. Catatan kecil tentang waktu respons dicakup probe manual terpisah. Penambahan pengukuran waktu ke runner tetap ditunda.
