# Review, main, 2026-12-28

**Reviewed by**: Sol 6.2 high (author on gpt-6.3-astra)
**Scope**: 26 files, main vs origin/main, `e53a832..f524b14`
**Verdict**: Changes requested

## Summary

Worker menyimpan kebijakan, mengatur slot dan membatasi byte per arah. Koreksi dependensi 017 dan perbaikan BUG-001 untuk GET tunggal lulus pemeriksaan independen. Dua percobaan loopback memperlihatkan jatah retry tetap berkurang saat jaringan hilang selama menunggu slot dan saat segmen kedua meminta login setelah lanjut.

## Major

### 🟠 Retry dikirim saat luring setelah menunggu slot host, `apps/bdsm/segments.inc:362`

**Problem**: `admission.inc:74–87` memeriksa jaringan saat memilih file. Bila host penuh, file tetap aktif. Saat slot bebas, `schedule` langsung memanggil `launch` dan menaikkan penghitung pada baris 379–385. Dalam profil privat dengan lima slot, GET pertama menerima 503. Empat GET lain menahan empat koneksi host. Setelah 2,4 detik file pertama aktif dengan nol retry. Saya mengaktifkan penanda `offline` lalu melepas empat GET. Server menerima GET kedua dan SQLite mencatat satu retry selama penanda masih ada.

**Why it matters**: AC-4 melarang pemakaian jatah selama jaringan belum siap. Pekerjaan yang menunggu koneksi juga menahan slot file dan dapat menghalangi host lain sesuai AC-1.

**Suggested fix**: Pastikan slot koneksi tersedia dan periksa kembali jaringan serta tenggat tepat sebelum mengirim retry. Kembalikan pekerjaan yang tertahan ke antrean tanpa mendebit percobaan atau kehilangan rentang. Uji perubahan jaringan saat semua slot host terisi, lalu pastikan hanya satu retry dimulai sesudah tersambung kembali.

### 🟠 BUG-001 masih terjadi pada retry rentang paralel, `apps/bdsm/public.m:412`

**Problem**: Sesudah jeda dan lanjut, `controls.inc:117` mengembalikan batas ke dua permintaan. Hanya handle pertama ditandai `chargedRetry` karena `segments.inc:379–385` mengosongkan due. Pada berkas sintetis 3 MiB dengan ETag kuat, segmen pertama sah dan rentang berikut menerima 503. Saya menjeda saat backoff lalu melanjutkan. Server menahan rentang 1 MiB dan menjawab 401 pada rentang 2 MiB. Worker masuk `waiting/login` dengan `attempts=1`, padahal belum ada retry yang berhasil atau gagal sementara.

**Why it matters**: Pemulihan akses menghilangkan satu dari lima retry otomatis yang tersedia. Urutan jawaban segmen menentukan hitungan meski pekerjaan sama.

**Suggested fix**: Pertahankan satu permintaan selama retry pertama sesudah pemulihan sampai hasilnya diketahui, atau lacak debit per percobaan pada pekerjaan dan kembalikan sekali saat login menahan pekerjaan. Uji dua rentang dengan 401 dan 403 pada rentang kedua sesudah jeda atau restart. Pertahankan hitungan percobaan terdahulu.

## Minor

### 🟡 Skenario 73 jam memakai dua penyebab penolakan sekaligus, `tests/macos/queue024.m:29`

**Problem**: Waktu 73 jam sebelum pukul 22.00 setempat jatuh pada pukul 21.00. Klaim juga gagal bila pemeriksaan konektivitas dihapus karena jendela masih tutup. Klaim berikutnya langsung diuji pada waktu pembukaan.

**Why it matters**: Cetakan PASS untuk luring selama 73 jam kurang membuktikan penahanan saat jendela masih terbuka dan penyambungan kembali setelah jendela tutup.

**Suggested fix**: Mulai luring di dalam jendela yang sah, sambungkan kembali lebih dari 72 jam kemudian pada jam tutup, pastikan belum ada klaim dan periksa satu klaim pada pembukaan berikutnya.

## Strengths

- Commit terpisah `0efd3f5` menguji jumlah referensi positif, hanya satu sisi probe ke BTE, inti mandiri, `skipped=0` dan satu pustaka sistem. Keluaran negatif mencakup arah terbalik, dependensi UI, pustaka tambahan dan sisi ganda.
- Klaim pengiriman memakai transaksi SQLite, versi tujuan dan dua batas slot. Pemeriksaan sebelum bagian berikutnya memvalidasi ulang versi, keadaan dan jendela UTC.

## Test coverage

Saya memeriksa diff dan konteks 26 berkas. `python3 -B tests/macos/verify_dependencies.py` lulus tiga kelompok. `blood map --deps probe` menunjukkan satu sisi berbobot 75 dan `skipped=0`. Untuk BTE hasilnya hanya `skipped=0`. `git diff --check` bersih.

Saya membangun worker dari HEAD di direktori privat sementara, menjalankan `login_wait` serta harness native `queue024.m`, lalu memeriksa dua reproduksi di atas dengan HTTP loopback dan SQLite sementara. Urutan 503 lalu 401 menyisakan nol percobaan dan dua 503 lalu 401 menyisakan satu untuk GET tunggal. Harness meliputi jendela Jakarta, transisi waktu New York, slot, persetujuan dan debit dua arah. Pekerjaan tujuan sintetis hanya membuktikan kebijakan lokal. Bukti pengiriman nyata gabungan dijadwalkan pada 026.
