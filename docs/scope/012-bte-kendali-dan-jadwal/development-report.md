# 012 · Verifikasi pengembangan

Leader Astra menulis kode dan uji pada thread utama. Developer memeriksa hasil secara terpisah. Basis desain 85aa58d pada main. BTE tidak memerlukan kapabilitas tambahan. Probe membangun Plan dua tujuan yang sama dengan jurnal 0002 dan mengendalikan tujuan pertama. Setiap transaksi memulai proses Blood baru.

| Kriteria | Ekspektasi dan observasi | Perintah | Keluar |
|---|---|---|---|
| AC-1 | Satu jeda menghasilkan versi 2. Replay identik tetap 2, benturan, penolakan dan versi basi memberi kode berbeda. Lanjut setelah batal ditolak. | python3 tests/macos/control.py | 0 |
| AC-2 | SIGKILL setelah commit batal. Generasi 2 memeriksa inode dan isi melalui host. Hasil terbit tetap ada. Hanya bagian sendiri dengan bukti absen dihapus. Konflik mempertahankan kedua file. Sumber dan bagian asing tetap ada. | python3 tests/macos/control.py | 0 |
| AC-3 | Simulasi Asia/Jakarta mulai pukul 23.00. Setelah 72 jam, jeda dan jendela lama menolak mulai. Dua penulis bersaing pada tengah malam, tepat satu diterima. Antrean memilih tiket 2 lalu tiket 1 pada giliran keempat. | python3 tests/macos/control.py | 0 |
| AC-4 | Dua slot. Dari 90 byte masuk, staging memakai 80 dan baca balik hanya memperoleh 10. Staging keluar mendapat 40. | python3 tests/macos/control.py | 0 |
| AC-5 | Batas host turun dari 8 ke 4. Satu milidetik sebelum tenggat ditolak. Lima retry otomatis, percobaan manual, syarat, luapan dan revisi diperiksa di paket. | python3 tools/check.py bte dan python3 tests/macos/control.py | 0 |
| Regresi | 29 uji lulus tanpa temuan lint. Kedua host dan workspace dibangun. Jurnal lama memulihkan 72 byte hanya setelah commit. | python3 tools/check.py dan python3 tests/macos/journal.py | 0 |

Uji memakai SQLite privat dan jam terkendali. Sinyal berhenti mengenai penulis pembatalan sesudah niat publikasi dicatat. Adapter produksi dan transaksi grup lintas tujuan tetap tanggung jawab host.

Developer pertama menemukan [BUG-001](bugs/BUG-001.md) dan [BUG-002](bugs/BUG-002.md). Setelah perbaikan, Developer kedua memverifikasi kedua regresi, termasuk niat 19 ditolak dan niat 20 diterima, serta Held versi 4 saat tenggat meluap.

## Setelah review pertama

Developer ketiga memeriksa [BUG-003](bugs/BUG-003.md), [BUG-004](bugs/BUG-004.md), [BUG-005](bugs/BUG-005.md) dan dua jalur isolasi. Leader menambahkan kasus tanpa pembatalan agar isolasi sendiri terbukti menolak retry. Seluruh perintah di tabel diulang dan keluar 0. Kini 33 uji paket lulus dengan lint bersih serta 10 skenario probe lulus. Pengambilalihan memulihkan jeda dan rentang, bukti baru menghormati tenggat awal dan pembatasan berlaku sekali juga saat batal.
