# Pengujian 012 · Kendali dan jadwal

**Lulus**. Tester independen `test012` menjalankan pengujian yang tersedia untuk tugas `control` pada 28 Desember 2026. Kelima kriteria [spesifikasi 0005](../../specs/bte/0005-kendali-dan-jadwal.md) terpenuhi pada inti BTE dan probe.

| Repositori | Cabang | Revisi yang diuji | Kode dan pengujian |
| --- | --- | --- | --- |
| bte | main | `ac0f768` docs(review) | `0a16640` fix(bte), [inti](../../../packages/bte/control_tests.blood), [probe](../../../apps/probe/control.blood), [integrasi](../../../tests/macos/control.py) |

Lingkungan uji memakai macOS 27.3.1 (26C91), arm64, Blood 0.0.23, Python 3.9.6 dan SQLite 3.54.0. Semua perintah Python dijalankan dari root dengan `PYTHONDONTWRITEBYTECODE=1` dan asersi aktif. Seluruh jurnal SQLite berada dalam direktori sementara privat.

## Hasil eksekusi

| Perintah | Harapan | Hasil pengamatan | Kode keluar |
| --- | --- | --- | --- |
| `python3 tools/check.py` | Inti dan tiga target konsumen lulus | 33 dari 33 uji BTE lulus, 0 dilewati, lint bersih. BDSM, BTFS dan probe berhasil dibangun. | 0 |
| `python3 tests/macos/control.py` | Keputusan tetap konsisten lintas proses dan setelah interupsi | 10 skenario lulus, termasuk tiga kasus SIGKILL dan persaingan dua penulis | 0 |
| `python3 tests/macos/journal.py` | Hanya checkpoint yang sudah tercatat boleh dipakai | Jumlah byte unik 0 sebelum tulis tuntas, 0 setelah flush, 72 setelah commit. Satu tujuan terverifikasi, hanya tujuan 1 dilanjutkan pada 72/100. Sumber tetap ada. | 0 |
| `python3 tests/macos/workspace.py` | Dua klon bersih, kegagalan terisolasi dan BTE bisa berdiri sendiri | Kedua klon lulus dan tetap bersih. Injeksi sintaks salah menghasilkan kode 1 sesuai harapan pada BDSM, BTFS dan BTE. Host saudara tetap lulus. BTE mandiri meluluskan 33 uji sebelum injeksi. | 0 |

## Bukti penerimaan

| Kriteria | Perilaku yang diharapkan | Hasil pengamatan | Bukti | Putusan |
| --- | --- | --- | --- | --- |
| AC-1 | Hak, lingkup dan versi membatasi delapan tindakan. Perintah identik berlaku sekali. | Jeda dan pengulangan menghasilkan kode 1 lalu 2 dengan versi tetap 2. Konflik ID, penolakan hak dan versi basi menghasilkan 3, 4 dan 5. Jeda bertahan setelah dibuka ulang. Lanjut setelah batal ditolak. | control.py dan uji perintah, verifikasi, retry di control_tests.blood | Lulus |
| AC-2 | Batal menyimpan veto hapus dan hanya mengizinkan pembersihan bagian sendiri dengan bukti pasti. | Setelah SIGKILL, versi 6 memuat batal dan veto. Pemilik kedua memeriksa inode dan isi. Hasil terbit bertahan, absen mengizinkan penghapusan bagian sendiri, konflik mempertahankan kedua berkas. Sumber dan bagian asing tetap utuh. Niat 19 ditolak saat dipakai ulang dan 20 diterima. | control.py, kasus publikasi dan pengambilalihan | Lulus |
| AC-3 | Prioritas dan FIFO memberi giliran pada pekerjaan lama. Mulai hanya sekali dalam jendela sah. | Tiket 2 terpilih dulu dan tiket 1 pada giliran keempat. Setelah 72 jam luring, jeda dan jendela lama memblokir mulai. Di tengah malam Jakarta, dua penulis mendapat kode 1 dan 6 untuk kejadian 4. Checkpoint saat penutupan diterima, mulai baru ditolak. | control.py, uji antrean dan simulasi jam berulang di bawah | Lulus |
| AC-4 | Sisa terkecil dari empat batas berlaku untuk slot dan byte tiap arah. | Probe traffic mengeluarkan `2 1 2 80 10 40`. Tersedia dua slot. Staging masuk dan baca balik berbagi 90 byte menjadi 80 dan 10. Staging keluar mendapat 40. Pengujian paket memblokir slot kosong dan anggaran terlampaui. | control.py dan uji saldo arah | Lulus |
| AC-5 | Maksimum lima retry otomatis, hormati tenggat server, kurangi kapasitas dan tahan kerja yang belum aman. | Jeda 1980, 2023, 4023, 8023 dan 16023 ms dengan sampel 23 ms serta batas awal server. Satu ms terlalu dini ditolak. Syarat tertunda menjaga kuota. Kapasitas 8 turun ke 4 sekali per versi, termasuk saat batal atau efek meragukan. Perubahan revisi meminta rencana baru. | control_tests.blood dan control.py | Lulus |

Regresi BUG-001 sampai BUG-005 lulus. Pengambilalihan memulihkan checkpoint dan jeda. Bukti absen yang cocok mengizinkan percobaan pada 5000 ms dan menolak 4999 ms. Luapan tenggat menahan kerja pada versi 4. Kerusakan saat transfer maupun publikasi menghalangi retry dan pembersihan, dengan dan tanpa pembatalan.

## Jam berulang di New York

Uji manual independen memakai `blood build probe.main -o "$dir/probe"` dengan `dir` dari `tempfile.TemporaryDirectory()` bermode 0700. Build dan sesi Python keluar 0. Untuk mengulang, gunakan `transact(Path(dir), *event)` dari tests/macos/control.py secara berurutan pada satu jurnal baru. Setiap baris berikut memuat lima nilai event dan tiga kolom hasil yang diamati. Probe membuka jendela dua jam untuk kejadian 1.

Pada 1 November 2026 pukul 01.05 di `America/New_York`, Python ZoneInfo menghasilkan `1793509500000` ms UTC untuk fold 0 dan `1793513100000` untuk fold 1. Harapannya, waktu kedua dapat melanjutkan pekerjaan hanya dengan batas UTC asli.

| Event | Kode | Versi | Kejadian |
| --- | --- | --- | --- |
| `1 1 10 1 0` | 1 | 2 | 0 |
| `10 2 1793509500000 1 1793509500000` | 1 | 3 | 1 |
| `16 3 1793509500001 0 0` | 1 | 4 | 1 |
| `10 4 1793513100000 1 1793513100000` | 6 | 4 | 1 |
| `10 4 1793513100000 1 1793509500000` | 1 | 5 | 1 |

Pergeseran satu jam ditolak pada versi 4. Kelanjutan dengan batas asli diterima. Pembacaan ulang melalui `transact(Path(dir))` menghasilkan `1 5 false false false false false 0 1 0 0`. Kasus ini masih manual sesuai [catatan review](review-report.md).

## Batas pengujian

Probe menjalankan proses Blood, transaksi SQLite dan operasi berkas lokal dengan waktu terkendali. Host memasok zona, bukti dan penghitung. Integrasi antarmuka, adapter produksi dan pengujian produk penuh AT15, AT17 serta TF12 mengikuti scope produk. Tidak ada kegagalan tak terduga atau kriteria 012 yang dilewati.
