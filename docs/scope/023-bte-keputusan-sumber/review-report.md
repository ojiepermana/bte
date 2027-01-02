# Review, main, 2027-01-02

**Reviewed by**: Terra (author: gpt-6.3-astra dan gpt-6.2-sol)
**Scope**: 15 berkas, 13e5942 dibanding 0dc2b69
**Verdict**: Blocked

## Summary
Perubahan menambahkan keputusan sumber per revisi dan referensi penghapusan privat untuk kualifikasi lokal. Rancangan mempertahankan batas produksi dan menyediakan uji lintas proses serta pemulihan jurnal lama. Namun pembatalan retensi setelah crash sebelum penghapusan ditolak, dan retry selanjutnya dapat menghapus sumber.

## Blockers
### 🔴 Pembatalan ditolak setelah niat penghapusan tersimpan, `shared/macos/SourceCleanup.swift:188`
**Problem**: Perintah `cancel` dan `pause` hanya diterima saat state `open`, sedangkan `keep` ditolak pada `intent`. Setelah crash sebelum `unlink`, state tetap `intent` meskipun sumber masih ada. Reproduksi independen dengan fixture privat: `clean` pada tenggat dihentikan pada event `before`, status `3 intent`, `cancel` mengembalikan `held unsafe`, dan `retry` menghasilkan `4 deleted`; sumber tidak ada.
**Why it matters**: Pengguna tidak dapat membatalkan retensi yang belum berefek setelah restart. Retry yang sah dapat menghapus sumber meskipun permintaan pembatalan telah diajukan. Ini melanggar AC3 dan serialisasi pembatalan dalam spesifikasi 0008; temuan memblokir gate lokal, walau eksekutor produksi belum aktif.
**Suggested fix**: Rekonsiliasi niat di bawah transaksi dan hak yang sama, terima pembatalan secara durabel ketika sumber terbukti masih ada dan efek belum terjadi, serta tahan keadaan yang benar-benar ambigu. Tambahkan regresi crash sebelum efek, pembatalan, restart dan retry yang memastikan sumber tetap ada; pertimbangkan juga pause dan keep.

## Strengths
- Klaim generasi memagari pemulihan jurnal lama setelah veto; BUG-001 memiliki regresi untuk keep, pause, cancel dan veto.
- Perubahan menjaga fitur tetap 0/2 dan memisahkan kualifikasi layanan serta perangkat dari bukti lokal.

## Test coverage
Tes mencakup tenggat, veto, dua proses, pembaca aktif, perubahan tujuan dan crash pada kedua sisi unlink. Kasus gabungan crash sebelum unlink diikuti pembatalan retensi belum dicakup; reproduksi independen di atas menunjukkan kegagalannya. Review ini tidak menyatakan seluruh suite atau layanan eksternal lulus.
