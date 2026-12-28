# 0002. Jurnal pekerjaan per tujuan

**Date**: 2026-12-28
**Status**: In Progress

## Summary

Anda dapat menutup worker setelah satu pengiriman berhasil. Saat dibuka lagi, konsumen melihat bukti lama dan melanjutkan hanya tujuan yang masih aman.

## Context

Scope 004 memperluas Plan 0001 di packages/bte. Host memiliki penyimpanan dan bukti eksternal. Satu keputusan tentang batas transaksi mengikat ketiga fitur.

## Requirements

* AC-1 (BTE-005, BTE-019). Host mengakui permintaan setelah transaksi seluruh tujuan berhasil. Replay identik memakai ID lama. Pemilik lama, versi usang dan migrasi gagal tidak mengubah jurnal. Setelah riwayat disembunyikan dan proses dimulai ulang, satu dari dua tetap berhasil dan hanya tujuan kedua pada 72% dapat dilanjutkan. Sumber tetap terlindungi.
* AC-2 (BTE-010). Setelah proses mati sebelum flush, sesudah flush sebelum commit atau sesudah commit, hanya rentang persisten yang diakui dan tercatat yang pulih. Revisi, referensi sementara dan sesi, niat publikasi serta bukti tetap terikat. Uji batas 2 detik dan 16 MiB secara terpisah.
* AC-3 (BTE-008). Snapshot memuat urutan terakhir. Konsumen mengabaikan duplikat dan meminta snapshot jika ada celah. Byte unik tidak berlipat. Total yang tidak diketahui tidak memberi persentase.
* AC-4 (BTE-009). Empat kegagalan menghasilkan alasan dan tindakan aman. Efek ambigu menghentikan retry otomatis.

## Options considered

Snapshot saja murah dibaca tetapi membuang peristiwa antara dua pembacaan. Jurnal transisi membutuhkan ruang dan validasi urutan tetapi bisa diputar ulang.

## Decision

Pilih jurnal transisi dengan snapshot dari BTE. Host menyimpan masukan yang lolos beserta versi dalam transaksi pendek. **Implementation skills**: tidak ada tambahan.

## Rationale

Versi sekaligus nomor peristiwa membuat perubahan keadaan dan kemajuan terlihat bersama. Probe menguji kontrak dengan SQLite lokal tanpa menambah dependensi inti.

## Feature design

| Nilai | Sumber dan aturan |
|---|---|
| Identitas | ID permintaan yang unik di aplikasi juga menunjuk Plan tetap beserta grup, sumber, izin dan daftar rute. Pasangan ID dan indeks rute menjadi kunci pekerjaan. Keputusan sumber awal Simpan untuk revisi itu. Visibilitas terpisah. |
| Eksekusi | Host memeriksa format, migrasi, reservasi dan hak eksklusif. Host memberi generasi pemilik positif yang meningkat setelah pemilik lama berhenti. Ambil pekerjaan antre, aktif terputus atau jaringan yang sudah jatuh tempo. Tambah percobaan. Setiap perubahan membandingkan versi dengan baris terkini dalam transaksi penulis. |
| Checkpoint | Host memberi referensi privat tetap untuk tujuan sementara dan sesi OS. Setelah flush atau konfirmasi server, ajukan rentang [awal, akhir) u64 beserta referensi bukti positif untuk revisi dan sesi yang sama. Gabungkan cakupan tanpa menghitung ulang. Tolak rentang di luar ukuran. Jam monoton host dan jumlah perubahan sejak penyimpanan terakhir menentukan kapan meminta flush. Pemeliharaan WAL berjalan terpisah. |
| Publikasi | Catat ID niat sebelum efek. Hanya bukti verifikasi host untuk versi akhir dan niat itu menutup pekerjaan. Niat terbuka tanpa hasil menuntut rekonsiliasi. Tidak ada operasi hapus. |
| Peristiwa | Setiap transisi sah menambah satu urutan. Host memberi waktu UTC milidetik dan laju byte per detik. Tahap, percobaan, ID, byte unik dan ukuran opsional berasal dari pekerjaan. Publikasikan hanya setelah commit. |
| Kegagalan | Host memberi tahap, kode dan kepastian. Izin meminta akses, integritas meminta verifikasi, jaringan tanpa efek menunggu waktu UTC retry dari host, hasil tak pasti atau efek mungkin terjadi meminta rekonsiliasi. Tanpa teks bebas atau referensi sesi dalam peristiwa. |

API Blood membuat pekerjaan dari Plan, menerapkan satu transisi pada versi yang diharapkan, menghasilkan snapshot, menilai urutan dan ambang. Kegagalan validasi mempertahankan keadaan lama. Host membaca ulang setelah commit yang hasilnya tidak diketahui. Host membatasi batch, menjaga bukti selama masih dipakai dan menghentikan mutasi pada format tak dikenal. Tidak ada konfigurasi layanan baru.

Host menyimpan Request, Grant dan Conditions asli untuk membentuk kembali Plan pada waktu penerimaan. Sebelum mengambil atau melanjutkan pekerjaan, host memeriksa ulang izin, identitas dan revisi nyata. Generasi harus cocok pada setiap penulisan selain pengambilalihan. Niat memerlukan cakupan penuh dan menunjuk rute tetap termasuk nama dan prasyarat. Niat terbuka mengalahkan retry. Setiap bukti tetap menunjuk rentang asalnya. Host dapat menyimpan u64 sebagai delapan byte. Laju tanpa sampel dan persentase untuk total nol atau tidak diketahui tetap kosong. Uji proyeksi terpisah karena 0001 mensyaratkan ukuran.

Host menetapkan tenggat jaringan dengan jeda meningkat, variasi acak dan batas server. Jurnal membatasi lima retry otomatis, terpisah dari pengambilalihan. Integritas menuntut isolasi dan investigasi. Aksi lanjutan di luar pencatatan menunggu worker.

## Build plan

1. AC-1. Buktikan penerimaan satu rencana sampai pembacaan ulang lewat probe dan SQLite privat dengan WAL, foreign keys dan synchronous FULL.
2. AC-1, AC-2. Tambah pagar versi, dua tujuan, rentang, niat dan hasil. Matikan penulis di tiga batas dan cocokkan snapshot.
3. AC-3, AC-4. Uji urutan, duplikasi, ukuran opsional, ambang dan matriks kegagalan lewat Blood serta regresi probe.

## Consequences

Host bertanggung jawab atas kejujuran bukti dan transaksi. Uji memakai referensi sintetis. Tidak ada migrasi produk. Untuk rollback kembalikan inti dan probe bersama serta buang hanya data uji privat.

## Follow-up

008 dan 009 membuktikan cadangan, migrasi dan restart masing masing. 023 menentukan aksi sumber. B02 menunggu pengujian produk.
