# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 10 files, main vs origin/main, 95db1d9..056e9c6
**Verdict**: Changes requested

## Summary

Adapter memeriksa prefiks sebelum melanjutkan salinan dan mencatat niat sebelum memindahkan berkas. Bukti akhir mengikat hasil baca balik ke versi yang diperiksa. Uji interupsi masih dapat lulus bila adapter mengabaikan batas dua detik.

## Major

### 🟠 Batas waktu penyimpanan progres belum diuji secara terpisah, `tests/macos/local_copy.py:89`
**Problem**: Kasus checkpoint menerima sembarang batas positif di bawah panjang muatan 17 MiB lebih 13 byte. Pada mesin cepat, batas 16 MiB sudah memicu sinkronisasi. Menghapus syarat waktu di `shared/macos/LocalCopy.swift:156` tetap meloloskan seluruh kasus itu. Uji Blood memeriksa fungsi lain yang tidak dipanggil Swift.

**Why it matters**: Pada salinan lambat, proses yang terhenti dapat kehilangan progres lebih dari dua detik tanpa terdeteksi oleh uji AC-2. Spesifikasi 0004 baris 38 mewajibkan batas yang tercapai lebih dahulu.

**Suggested fix**: Gunakan jam monoton yang bisa dikendalikan probe. Uji satu penulisan dengan waktu di bawah dua detik hingga tepat 16 MiB. Uji terpisah dapat melewati dua detik saat ukuran masih di bawah 16 MiB dan masih ada data tersisa. Matikan proses setelah checkpoint pertama, cocokkan batas dan hash persisten lalu lanjutkan dengan kuota hanya sebesar sisa berkas.

## Minor

### 🟡 Bukti tanpa waktu atau referensi sumber belum diuji, `packages/bte/integrity.blood:18`
**Problem**: Semua contoh bukti memberikan waktu dan referensi sumber positif. Kasus versi salah hanya mengubah versi yang dibandingkan.

**Why it matters**: Jika pemeriksaan metadata wajib terhapus, hasil baca balik yang cocok bisa lolos meskipun catatan bukti tidak lengkap.

**Suggested fix**: Uji bukti yang cocok dengan waktu nol, referensi sumber nol serta dua versi bernilai nol secara terpisah. Pastikan ketiganya tertahan.

## Strengths

* Uji setelah rename membandingkan inode dan bukti pada dua pemulihan berurutan. Publikasi ganda akan terdeteksi.
* Uji berkas besar membandingkan sumber dan tujuan memakai cmp serta mengukur memori proses pekerja secara terpisah.

## Test coverage

Saya meninjau diff, isi sepuluh berkas, spesifikasi 0002 sampai 0004 dan laporan pengembangan. Pemeriksaan `git diff --check` lulus. Laporan mencatat 23 tes Blood dan uji macOS hingga 4294967299 byte. Tinjauan statis mencakup AC-1 sampai AC-4. Bukti eksekusi berasal dari laporan pengembangan.

# Review ulang, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 12 files, main vs origin/main, 95db1d9..e0603a5
**Verdict**: Approve

## Summary

Saya memeriksa ulang AC-1 sampai AC-4 dan menutup kedua temuan putaran pertama. Uji SIGKILL kini membuktikan batas ukuran dan waktu secara terpisah. Inti menahan bukti dengan waktu nol, referensi sumber nol atau kedua versi nol.

## Strengths

* Jam tetap memicu checkpoint tepat pada 16 MiB. Kenaikan 0,5 detik per blok memicunya pada 4 MiB. Kedua kasus memeriksa SHA256 prefiks dan menyelesaikan salinan dengan ruang tepat sebesar sisa berkas.
* Pemulihan setelah rename mempertahankan inode dan bukti yang sama. Uji perubahan satu byte memastikan isolasi bertahan pada percobaan kedua dan sumber tetap utuh.

## Test coverage

Saya meninjau diff dan 12 berkas beserta spesifikasi 0002 sampai 0004. `git diff --check 95db1d9..e0603a5` lulus. Dalam salinan sementara privat, saya menjalankan `python3 tools/check.py bte` dan `python3 tests/macos/local_copy.py`. Seluruh 23 tes Blood dan skenario macOS AC-1 sampai AC-4 lulus. Pembandingan independen dengan cmp cocok pada 134217728 byte dan RSS puncak pekerja mencapai 10715136 byte. Bukti uji 4294967299 byte berasal dari laporan pengembangan.

# Review regresi BUG-003, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 14 files, main vs origin/main, 95db1d9..8137327
**Verdict**: Approve

## Summary

Saya meninjau perubahan terpadu dan menerima hasil review ulang AC-1 sampai AC-4. Tiga pemakaian baru di probe menjelaskan kenaikan hitungan dari 42 menjadi 45. Koreksi BUG-003 mempertahankan pemeriksaan jalur, jumlah referensi, skipped=0 dan pustaka sistem.

## Strengths

* Uji masih menolak perubahan jumlah referensi atau tambahan pustaka. Probe hanya meneruskan ukuran, waktu dan kategori perbandingan ke inti Blood.

## Test coverage

Saya membangun probe dari dua arsip Git dalam direktori sementara privat. `blood map --deps probe bte` menghasilkan 42 pada 95db1d9 dan 45 pada 8137327, keduanya dengan skipped=0. Pada kedua biner, `otool -L` hanya mencantumkan libSystem. Tujuh pemanggilan langsung pada 8137327 menghasilkan tiga derajat bukti yang sesuai dan menahan waktu nol, kategori asing, ukuran melampaui u64 serta ukuran nonnumerik. `git diff --check 95db1d9..8137327` lulus. Bukti pengujian jendela dan restart berasal dari laporan pengembangan.
