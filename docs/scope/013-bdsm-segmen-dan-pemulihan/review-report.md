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
