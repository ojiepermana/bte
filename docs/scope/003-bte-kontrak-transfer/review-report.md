# Review, main, 2026-12-28

**Reviewed by**: review003, model sesuai catatan penugasan Leader (author on gpt-6.3-astra)
**Scope**: 11 files, main `79c03f0e289be8a042ed09321c9e42dd8eae98dc` vs origin/main `e57e423824553c8b070da01b3bb4c30cda60ed2f`
**Verdict**: Changes requested

## Summary

Kontrak 003 memeriksa versi, identitas, bukti izin dan biaya rute sebelum membekukan permintaan. Probe memakai dua nama untuk inode yang sama. Peninjauan kode menemukan dua keputusan anggaran yang perlu diuji sebelum integrasi.

## Major

### 🟠 Batas ukuran adapter belum diuji, `packages/bte/contract.blood:121`

**Problem**: Tes di `packages/bte/contract_tests.blood:95` memicu `Limit` melalui jumlah koneksi. Kasus pada baris 117 menguji batas yang belum diketahui. Seluruh ukuran yang diketahui masih di bawah batas adapter.

**Why it matters**: Menghapus pemeriksaan `size > limit` akan meloloskan file di atas batas rute tanpa menggagalkan tes. Mengubah operator ke `>=` juga bisa menolak ukuran yang sah.

**Suggested fix**: Gunakan sumber 60 byte dengan ruang dan koneksi cukup. Periksa bahwa batas 59 menghasilkan `Limit`, batas 60 menghasilkan `Ready`, dan `freeze` menolak kasus pertama.

### 🟠 Anggaran koneksi bersama belum diuji, `packages/bte/plan.blood:21`

**Problem**: Tes banyak tujuan di `packages/bte/contract_tests.blood:123` memakai dua rute lokal. Keduanya membutuhkan nol koneksi. Tes relay memeriksa satu rute melalui `preview` dan melewati `charge`.

**Why it matters**: Jika simulasi berhenti mengurangi koneksi setelah rute pertama, dua unggahan serentak dapat lolos dengan satu koneksi. Seluruh tes saat ini masih bisa lulus.

**Suggested fix**: Gunakan dua unggahan ke nama unik, masing masing dengan bukti sah dan kuota yang cukup. Periksa bahwa tiap rute sendiri lolos dengan satu koneksi, pembekuan bersama mengembalikan `Limit` dengan satu koneksi dan berhasil dengan dua.

## Strengths

* Probe memeriksa alias dengan `linkat` dan `fstatat` di direktori privat. Kode inti menerima identitas sebagai nilai tanpa dependensi OS.
* `freeze` membandingkan muatan lengkap sebelum replay. Pengujian mengubah kapasitas, aturan dan nama tujuan untuk memeriksa kestabilan salinan.

## Test coverage

Saya memeriksa diff dan seluruh 11 berkas pada SHA di atas. `git diff --check e57e423...79c03f0` lulus. Laporan pengembangan mencatat sembilan tes luring, probe dan uji grafis Mac lulus pada implementasi `fcd7248`. Peninjauan ini memakai hasil tersebut dan inspeksi kode. Kasus alias, revisi berukuran sama, izin kedaluwarsa, nilai tak diketahui, luapan margin, kapasitas bersama, tujuan ganda dan replay memiliki pemeriksaan eksplisit. Dua temuan di atas menyangkut cakupan pengujian AC-3 dan AC-4.

# Review ulang, main, 2026-12-28

**Reviewed by**: review003b, model sesuai catatan penugasan Leader (author on gpt-6.3-astra)
**Scope**: 13 files, main `84f2baa` vs origin/main `e57e423`
**Verdict**: Approve

## Summary

Saya memeriksa ulang kedua temuan [BUG-001](bugs/BUG-001.md) pada perubahan sejak `79c03f0` dan meninjau seluruh kontrak 003. Dua tes tambahan membuktikan batas ukuran inklusif dan pengurangan koneksi antarrute. Kedua temuan selesai.

## Strengths

* Tes ukuran memeriksa hasil pratinjau dan pembekuan pada dua nilai bersebelahan.
* Tes dua unggahan membuktikan tiap rute sah sendiri, lalu memeriksa hasil gabungan dengan satu dan dua koneksi.

## Test coverage

Saya menjalankan `python3 tools/check.py bte` pada `84f2baa`. Pemeriksaan tipe dan lint lulus serta 11 dari 11 tes berhasil. `git diff --check e57e423...84f2baa` juga lulus. Laporan pengembangan dan BUG-001 mencatat hasil probe, uji grafis serta tiga mutasi yang terdeteksi. Perubahan sejak review pertama hanya menyentuh tes dan catatan.
