# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol high (author on gpt-6.3-astra)
**Scope**: 20 berkas, main ade8aff terhadap 1eb477d
**Verdict**: Blocked

## Summary

Worker memvalidasi segmen sebelum menulis dan panel membawa pilihan beserta versi ke worker. Uji langsung dengan profil privat menemukan kegagalan saat melanjutkan setelah tidur, antrean tertahan oleh jeda, pembatalan gagal ketika folder berpindah dan penolakan isi biner yang sah.

## Blockers

### 🔴 Lanjut setelah tidur dapat menahan seluruh worker, `apps/bdsm/controls.inc:71`

**Problem**: Pada respons 200 yang telah menyimpan 2.000 byte, saya menjeda lalu mengaktifkan simulasi tidur. Lanjut di panel mendapat `folder`. Stream yang dijeda melewati pemeriksaan tidur di `apps/bdsm/public.m:363`. Nilai `slept` lama membuat `writable` terus gagal setelah bangun. Perintah `--resume 1` melalui `apps/bdsm/worker.c:469` lebih dulu menyimpan status antre, lalu mendapat `save-failed` dan mengubah mode worker menjadi `recovery`.

**Why it matters**: AC-3 dan AC-4 mensyaratkan pemulihan dengan pemeriksaan ulang dan jeda manual yang bertahan. Jalur lama menghilangkan jeda dan memblokir semua mutasi profil.

**Suggested fix**: Gunakan satu jalur lanjut untuk kedua perintah. Saat bangun, lepaskan permintaan lama dengan mempertahankan jeda dan cocokkan ulang identitas, izin, reservasi, bukti segmen dan revisi sebelum melanjutkan. Simpan perubahan status hanya jika transisi dapat dijalankan. Uji kedua jalur setelah tidur, termasuk status worker dan restart.

## Major

### 🟠 Jeda menghabiskan seluruh slot host, `apps/bdsm/segments.inc:315`

**Problem**: `pause_public` menahan penerimaan curl tetapi setiap handle tetap dihitung aktif. Saya memulai sembilan unduhan pada satu host lokal, menjeda delapan yang aktif lalu membuka aliran dari server. Jumlah GET tetap delapan. Pekerjaan kesembilan berstatus aktif dengan nol byte.

**Why it matters**: Pengguna yang menjeda pekerjaan untuk mendahulukan berkas lain tidak bisa memakai slot host sampai pekerjaan lama dilanjutkan atau dibatalkan. Enam belas handle yang dijeda juga dapat menahan antrean global.

**Suggested fix**: Kembalikan slot untuk permintaan yang aman dihentikan, simpan celahnya dan jadwalkan ulang saat lanjut sesuai batas host serta global. Uji antrean setelah jeda dan pastikan lanjut tidak melewati batas atau mengulang rentang sah.

### 🟠 Folder tujuan hilang menghalangi pembatalan, `apps/bdsm/controls.inc:91`

**Problem**: Pemeriksaan folder akhir dan izin mendahului penghentian handle. Saya mengganti nama folder tujuan saat GET tertahan. Kedua pilihan `keep` dan `discard` membalas `folder` dan status tetap `active`.

**Why it matters**: AC-1 dan AC-4 membutuhkan pembatalan segera. Saat volume lepas pengguna justru tidak dapat menghentikan permintaan atau mempertahankan pilihan batal.

**Suggested fix**: Hentikan permintaan dan catat niat batal sebelum mencoba pembersihan. Pertahankan bagian serta hak jika bukti belum cukup. Uji kedua pilihan saat folder hilang, setelah restart dan saat folder asli tersedia lagi.

### 🟠 Data biner sah dianggap halaman login, `apps/bdsm/segments.inc:179`

**Problem**: Pencarian substring `<form` pada 4.096 byte awal setiap segmen juga cocok dengan isi berkas biasa. Saya mengirim tiga segmen sah dengan ETag sama dan awalan biner diikuti `<form` pada segmen kedua. Worker berhenti di `waiting/response` dengan progres 2.097.152 dari 3.145.728 byte.

**Why it matters**: AC-2 perlu menolak halaman login sekaligus menerima representasi sah. Mencoba lagi dengan berkas yang sama akan selalu gagal di bagian itu.

**Suggested fix**: Gunakan tipe respons dan ciri struktur dokumen di awal badan setelah penanda teks atau spasi yang sah. Uji berkas biner dengan teks tertanam serta halaman login tanpa tipe pada segmen lanjutan.

## Strengths

- Buffer per permintaan membatasi penulisan hingga rentang, validator dan panjang konsisten. Pemulihan memeriksa sidik setiap bagian sebelum menyusun celah.
- Pengujian lokal mencakup hasil lebih dari 4 GiB, penyelesaian acak, proses mati, 416 dan pilihan campuran pada jendela nyata.

## Test coverage

Saya membaca perubahan dan pengujian AC-1 sampai AC-4 serta membangun `bdsm.main` dan menjalankan empat probe di atas dengan HTTP lokal dan profil privat sementara. Uji kapasitas saat ini membebaskan slot melalui batal. Uji tidur memakai transfer aktif dan uji jeda memakai restart. Kombinasi jeda dengan tidur dan pembatalan saat folder hilang masih luput. Uji laju memeriksa kisaran jumlah koneksi, sehingga peningkatan minimal 5 persen dan penarikan koneksi yang tidak membantu juga perlu pembuktian terukur.

## Tinjauan ulang main edea176

**Reviewed by**: gpt-6.2-sol high (author on gpt-6.3-astra)
**Scope**: 26 berkas, main edea176 terhadap 1eb477d
**Verdict**: Changes requested

### Summary

Keempat temuan sebelumnya ditutup. Saya membangun `bdsm.main` dan menjalankan ulang kasus terkait pada server HTTP lokal dengan profil privat sementara. Satu kasus baru pada AC-2 masih menerbitkan halaman autentikasi.

### Major

#### 🟠 Komentar pembuka menyamarkan halaman login, `apps/bdsm/segments.inc:182`

**Problem**: Saya mengirim respons 200 tanpa Content-Type dengan BOM UTF8, komentar `<!-- authorization required -->`, baris baru dan `<html><body><form method="post"><input type="password"></form></body></html>`. Pemeriksaan berhenti di awal komentar. Worker menyimpan seluruh 111 byte sebagai `download.bin` dan mencatat `done`.

**Why it matters**: Pengguna menerima halaman login sebagai hasil lengkap meskipun AC-2 mewajibkan penolakan. Pemeriksaan awalan yang sama juga dipakai pada 206.

**Suggested fix**: Kenali komentar pembuka dan spasi di awal dokumen dalam batas penyangga, termasuk saat komentar terbelah antar callback. Uji respons 200 serta segmen lanjutan 206 tanpa tipe. Pertahankan uji data biner dengan tag tertanam.

### Strengths

Kedua perintah lanjut memakai pemeriksaan yang sama. Penjadwal memperoleh kembali slot ketika pengguna menjeda. Pembatalan memeriksa kepemilikan bagian privat secara terpisah dari ketersediaan folder akhir.

### Test coverage

* BUG-006 ditutup. `paused_sleep` menjaga jeda dan 2.000 byte setelah restart. Worker tetap siap. `capacity` memberi dua slot kepada antrean, lalu menahan permintaan lanjut saat 16 slot penuh.
* BUG-007 ditutup. `cancel_missing` meloloskan kedua pilihan batal ketika folder tujuan berpindah. Dua restart mempertahankan satu file kerja dan nol reservasi.
* BUG-008 ditutup. `binary` mencocokkan isi tiga segmen. `login` menahan dokumen HTML tanpa tipe pada rentang kedua.
* `transfer` untuk 6.291.473 byte, `interrupted`, `controls` dan `complete` lulus. Tujuh rentang mengambil data tanpa tumpang tindih, delapan respons salah menjaga parsial, hanya celah yang diminta kembali dan 416 dengan cakupan lengkap berhasil.

## Tinjauan independen ketiga, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol high (author on gpt-6.3-astra)
**Scope**: 27 berkas, main ec7e088 terhadap 1eb477d
**Verdict**: Changes requested

### Summary

BUG-009 ditutup. Worker menolak halaman login dengan BOM, komentar dan tag yang terpecah pada respons 200 maupun 206. Satu masalah AC-4 masih menghalangi publikasi ulang ketika nama tujuan kembali tersedia.

### Major

#### 🟠 Coba lagi menolak berkas terverifikasi yang menunggu nama tujuan, `apps/bdsm/controls.inc:90`

**Problem**: Saya menahan rentang kedua dari tiga, mengisi nama tujuan dengan berkas lain, lalu melepas respons. Worker menjaga isi lama dan mencatat `waiting/slot` dengan progres 3.145.728 byte. Setelah memindahkan berkas lain, saya mengirim `retry` dengan versi terkini, URL asli serta izin HTTP. Worker membalas `1 error fresh` dan tetap menunggu. Cabang dengan digest hanya menerima `paused`. Pemulihan juga menahan publikasi untuk alasan `slot` pada `apps/bdsm/public.m:177`.

**Why it matters**: Pengguna harus mengunduh ulang seluruh isi meskipun worker memiliki bukti lengkap dan nama semula sudah tersedia. Panel menyarankan nama baru untuk kegagalan lokal yang sudah dipulihkan.

**Suggested fix**: Izinkan retry eksplisit pada waiting/slot dengan digest. Periksa ulang bukti isi, identitas direktori dan reservasi melalui jalur publikasi eksklusif. Jika nama tetap terpakai, laporkan alasan dilewati dan pertahankan bagian. Uji saat nama terpakai, sesudah dibebaskan dan setelah restart. Pastikan jumlah GET tetap tiga dan artefak hanya satu.

### Strengths

Pemulihan mengukur celah dari bukti rentang yang sudah diperiksa. Jeda melepaskan slot dan pembatalan tetap tersedia saat tujuan berpindah.

### Test coverage

Saya membangun `bdsm.main` dan menjalankan HTTP lokal dengan profil SQLite sementara privat. Transfer 6.291.473 byte memakai tujuh rentang dengan puncak dua koneksi. Uji pemulihan SIGKILL, delapan respons salah, 416 lengkap, kontrol versi, login tanpa tipe, prolog terpecah, biner, jeda saat tidur, kapasitas 18 unduhan dan batal saat tujuan hilang lulus. Probe konflik nama di atas mengonfirmasi temuan AC-4. Bukti transfer di atas 4 GiB dan panel AX berasal dari laporan pengembangan.

## Tinjauan independen keempat, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol high (author on gpt-6.3-astra)
**Scope**: 28 berkas, main 49060ed terhadap 1eb477d
**Verdict**: Approve

### Summary

BUG-010 ditutup. Saya menguji konflik nama dengan worker yang sama dan mengulangi skenario dengan restart. Keduanya menerbitkan berkas tepat sekali setelah pengguna memilih Coba lagi dan nama tujuan tersedia. Pemeriksaan terpadu AC-1 hingga AC-4 lulus.

### Strengths

- Perintah eksplisit memeriksa ulang hash, identitas direktori dan reservasi sebelum rename eksklusif. Pemulihan menjaga keputusan pengguna ketika nama tujuan kembali tersedia.
- Pengujian konflik memeriksa isi kedua berkas, jumlah GET, artefak, riwayat dan evaluasi lintas restart.

### Test coverage

Saya membangun `bdsm.main` dan menjalankan `retry_slot` dengan HTTP lokal serta profil privat sementara. Ketika nama terpakai, worker membalas `occupied`. Setelah nama bebas dan worker dimulai ulang, publikasi menunggu perintah pengguna. Sesudah retry dan restart kedua, jumlah GET tetap tiga dengan satu artefak, satu entri riwayat dan satu evaluasi. Pada probe terpisah tanpa restart, konflik menjaga versi dan isi berkas lain. Retry sesudah nama bebas menghasilkan `done` dengan isi 3.145.728 byte yang cocok, tiga GET dan satu artefak.

Uji langsung lain meliputi transfer 6.291.473 byte dalam tujuh rentang dengan puncak dua koneksi, kapasitas 18 pekerjaan, pemulihan setelah SIGKILL, delapan respons salah, 416 lengkap, login, biner, perubahan versi, jeda, pembatalan dan gangguan volume, tidur serta izin. Bukti transfer di atas 4 GiB dan panel AX pada revisi ini berasal dari laporan pengembangan.
