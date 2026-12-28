# Review, main, 2026-12-28

**Reviewed by**: review004, model sesuai catatan penugasan Leader (author on gpt-6.3-astra)
**Scope**: 11 files, main `7de371f` vs origin/main `943ba89`
**Verdict**: Changes requested

## Summary

Jurnal mengikat checkpoint ke revisi dan sesi, lalu memulihkan satu pekerjaan per tujuan lewat replay. Pagar pemilik dan pengujian transaksi mencakup kasus penulis lama. Dua keputusan pemulihan perlu diperjelas dan diuji agar konsumen dapat menentukan tindakan aman dari snapshot.

## Major

### 🟠 Kegagalan integritas setelah publikasi kehilangan tindakan isolasi, `packages/bte/journal.blood:143`

**Problem**: Setelah Acquire dan Publish pada berkas kosong, laporkan kegagalan integritas saat pemeriksaan hasil dengan efek terkonfirmasi. Niat masih tercatat. Kondisi pertama di recovery langsung memilih rekonsiliasi sehingga cabang isolasi pada baris 145 terlewati. Hal yang sama terjadi saat ada efek terkonfirmasi sebelum publikasi. Tes pada `packages/bte/journal_tests.blood:123` hanya menguji integritas tanpa efek sebelum publikasi.

**Why it matters**: BTE bagian 4 tentang kegagalan dan spesifikasi 0002 meminta isolasi serta investigasi hasil yang gagal pemeriksaan integritas. Konsumen yang mengikuti tindakan snapshot hanya menerima instruksi rekonsiliasi. Bukti kerusakan sudah pasti meskipun status publikasi masih perlu diperiksa.

**Suggested fix**: Pertahankan kewajiban isolasi pada kegagalan integritas dan tunjukkan kebutuhan rekonsiliasi saat niat terbuka atau efek meragukan. Uji efek terkonfirmasi serta niat terbuka. Periksa bahwa konsumen dapat mengenali isolasi, niat tetap tersimpan dan retry otomatis tetap tertahan.

### 🟠 Tes batas retry meloloskan tindakan pemulihan yang salah, `packages/bte/journal_tests.blood:154`

**Problem**: Sesudah lima retry, tes hanya memeriksa penerimaan kegagalan, penolakan Acquire dan jumlah percobaan. Mengganti tindakan AskUser pada `packages/bte/journal.blood:146` dengan Isolate atau Reconcile tetap meluluskan semua pemeriksaan tersebut.

**Why it matters**: Konsumen bergantung pada tindakan yang tersimpan untuk meminta keputusan pengguna setelah kuota habis. Tes saat ini bisa tetap hijau meski konsumen diarahkan mengisolasi hasil karena gangguan jaringan.

**Suggested fix**: Periksa tindakan AskUser dan tenggat kosong pada snapshot terakhir. Periksa juga bahwa kegagalan jaringan sebelum batas menolak tenggat kosong dan tenggat yang sama dengan waktu penulisan. Pastikan penolakan mempertahankan snapshot.

## Strengths

* Pengujian mengambil alih pekerjaan lalu menguji generasi usang dengan nomor urut terkini. Itu membuktikan pagar pemilik bekerja terpisah dari pagar versi.
* Probe menguji proses penulis yang mati di tiga batas penyimpanan dalam direktori privat. Pemeriksaan membaca ulang byte dan jurnal untuk tujuan kedua serta bukti sukses tujuan pertama.

## Test coverage

Saya memeriksa diff dan sebelas berkas, termasuk kontrak 0002 dan pengujian Blood serta SQLite. `git diff --check 943ba89...7de371f` lulus. Laporan pengembangan mencatat 18 tes Blood serta pengujian restart pada implementasi `10e9ebd`. Review ini memakai inspeksi alur dan laporan tersebut. Dua kasus di atas menyangkut tindakan pemulihan AC-4.
