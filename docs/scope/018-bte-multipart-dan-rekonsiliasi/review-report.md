# Review, main, 2027-01-02

**Reviewed by**: GPT-6 (author: Astra dan Sol; model efektif penulis tidak tersedia)
**Scope**: 19 files, branch versus 820abca33ee21683de3d3f703f293553ed541304 hingga a1d5482
**Verdict**: Changes requested

## Summary

Perubahan menambah keputusan rekonsiliasi di inti dan adapter S3 referensi dengan jurnal privat, serta uji MinIO sintetis. Dua celah pada perbandingan bagian dan masa berlaku kapabilitas perlu ditutup sebelum gate pengembangan lokal lulus. AWS dan R2 masih menunggu kualifikasi eksternal; review ini tidak menyatakan keduanya lulus.

## Major

### 🟠 Pengakuan bagian yang hilang ditimpa, `providers/s3/Multipart.swift:220`
**Problem**: Setelah seluruh halaman ListParts dibaca, `transfer` memperlakukan nomor yang tidak ditemukan sebagai bagian yang boleh dikirim, bahkan ketika jurnal sudah menyimpan ETag pengakuannya. Niat baru lalu mengganti catatan lama pada baris 235.
**Why it matters**: Bukti server yang tidak lagi cocok dengan pengakuan persisten merupakan perubahan bukti, bukan bagian yang belum diunggah. Pengiriman ulang menutupi ketidaksesuaian dan melanggar AC-2 yang mewajibkan menolak bukti berubah.
**Suggested fix**: Sebelum PUT, tahan jika bagian yang diakui di jurnal tidak ada di inventaris lengkap sesi yang sama; bedakan bagian yang belum diakui dan sesi yang terbukti hilang. Tambahkan regresi yang menghilangkan bagian berpengakuan dari ListParts dan memastikan tidak ada PUT atau finalisasi.

### 🟠 Kapabilitas profil tidak memiliki masa berlaku, `providers/s3/S3.swift:65`
**Problem**: `Profile` tidak menyimpan waktu observasi atau kedaluwarsa kapabilitas. Pemeriksaan `Grant.checked` dan `Grant.expires` pada baris 110 hanya membatasi izin dan kredensial; `conditional`, `versioned`, dan batas bagian dapat digunakan terus tanpa pemeriksaan kesegaran profil.
**Why it matters**: Adapter dapat mengizinkan mutasi berdasarkan kemampuan endpoint yang telah kedaluwarsa, padahal spesifikasi 0007 mengharuskan pemeriksaan kedaluwarsa sebelum mutasi. Ini dapat menghilangkan dasar keputusan kondisi final atau pemulihan.
**Suggested fix**: Ikat waktu observasi dan kedaluwarsa ke profil hasil uji, validasi sebelum setiap mutasi dan tahan profil basi. Uji masa berlaku di batas waktu dan setelah restart dengan kredensial yang tetap sah.

## Strengths

- Jurnal disimpan dan disinkronkan sebelum efek, dengan kunci eksklusif per pekerjaan dan pemisahan hasil ambigu dari retry.
- Pengujian MinIO mencakup balasan hilang, XML gagal, penulis pesaing, bukti terminal dan pembacaan penuh; laporan secara jelas memisahkan layanan eksternal yang belum diuji.

## Test coverage

Suite menguji restart dan pencocokan ETag yang berubah, tetapi belum menguji hilangnya bagian yang sudah diakui maupun kedaluwarsa kapabilitas profil. Bukti eksekusi MinIO dan regresi lokal diambil dari laporan pengembangan; review ini tidak menjalankan ulang suite atau layanan eksternal.
