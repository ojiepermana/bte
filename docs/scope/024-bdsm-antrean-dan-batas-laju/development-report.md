# 024 · Pengembangan dan verifikasi

Pada main di klon terisolasi, dasar e53a832. Leader Astra 6.3 menulis spesifikasi, kode dan tes di thread utama. Subagent arsitektur ars024 memeriksa kontrak dan dependensi. Cross024 (Sol 6.2 high) menemukan tiga keputusan yang kini tercantum dalam [0004](../../specs/bdsm/0004-antrean.md). Subagent dev024 (Sol 6.2 high) memverifikasi perubahan tanpa menulis. Debugger dbg024 (Sol 6.2 high) mereproduksi [BUG-001](bugs/BUG-001.md) pada 051c850. Leader memperbaikinya di 16404db.

## Bukti lokal

Semua data sintetis. Profil sementara privat di macOS 27.3.1 arm64, Blood 0.0.23, Clang 21 dan SQLite sistem. Tidak ada akun pengguna atau penyedia. Pengukuran berikut dari pengembangan 0616098 dan uji 051c850, kecuali bila disebutkan.

| Kriteria | Perintah dan hasil |
|---|---|
| AC-1 | `python3 -Bu tests/macos/queue024.py` memberi tiga slot, giliran keempat untuk antrean terlama dan kelima menurut prioritas. Tiga pekerjaan tetap dijeda sesudah restart. Pembatasan dua pengiriman per tujuan diuji juga dengan total tiga. |
| AC-2 | Harness native memakai kebijakan produk dan ekspor Blood. Jakarta 22.00 sampai 06.00, 73 jam luring, jam hilang dan berulang New York, daya, jaringan berbayar, prioritas dan revisi tujuan lulus. SQLite menolak klaim ganda. |
| AC-3 | Debit masuk 5 unduh, 3 baca balik dan 4 baca balik file kedua mencapai 12. Debit keluar 7 dan 2 mencapai 9 secara terpisah. File 32.768 byte pada 8.192 byte per detik selesai utuh dalam 2,28 detik melintasi empat detik kalender monoton. |
| AC-4 | Loopback 429 dan 503 menunggu 3,06 dan 3,86 detik. Timeout memakai tenggat uji satu detik. Lima retry berjarak 1,224, 2,748, 4,371, 8,754 dan 16,170 detik. Tidak ada GET ketujuh. Segmen awal sah dipertahankan. Pada 16404db respons login setelah satu dan dua 503 menyisakan nol dan satu retry terpakai. |
| AC-5 | `python3 -B tests/macos/verify_dependencies.py` lulus tiga kelompok. Pada 0efd3f5 `python3 -B tests/macos/verify.py` lulus. Hitungan berubah dari 45 ke 75 saat probe bertambah. Satu sisi, inti mandiri, skipped=0 dan hanya libSystem tetap wajib. |

`python3 tools/check.py` lulus semua target. `blood test` lulus 39, skipped=0. `python3 -Bu tests/macos/segments.py` oleh dev024 membuktikan 16 koneksi, delapan per host dengan konfigurasi 18 file dan 4.294.967.313 byte dalam 4.097 rentang. SHA256 598ed4806786fa423bd802d9dee7bc5ae76592536700bcae63b5e5523553f1c1. `python3 -Bu tests/macos/worker.py` dan `python3 -Bu tests/macos/download.py` lulus migrasi, validasi reservasi, IPC, AppKit, TLS lokal dan publikasi. Seluruh perintah tersebut keluar 0.

Batas pengiriman dan baca balik diuji dengan pekerjaan lokal sintetis. 026 memasok eksekutor tujuan. Angka laju adalah jatah penerimaan byte per detik monoton. Buffer jaringan dapat menerima data lebih awal. Tidak ada klaim beban gabungan atau kesiapan rilis.

Pada regresi host_wait dengan empat koneksi penuh, file tetap dalam antrean lalu mulai sekali sesudah jaringan pulih. Uji native kini memisahkan 05.00 saat luring dan 06.00 saat tersambung kembali setelah 73 jam. Keduanya keluar 0. Lihat [BUG-002](bugs/BUG-002.md).

Debugger dbg024c (Sol 6.2 xhigh) memeriksa debit pada rentang paralel setelah lanjut. Leader memperbaiki penanda per putaran. Uji gabungan parallel_login, host_wait dan login_wait lewat worker nyata keluar 0. Kasus 401 dan 403 mempertahankan jumlah sebelumnya dan satu MiB yang sudah sah.

Pada 2bf8e6f, segments.py mengulang 4.097 rentang dan hash yang sama, lalu tools/check.py lulus seluruh target. Dev024b (Sol 6.2 high) memverifikasi temuan reviewer secara terpisah dan menemukan [BUG-003](bugs/BUG-003.md) pada rangkaian gabungan. Dbg024d memeriksa event bersama. Setelah isolasi oleh Leader, python3 -Bu tests/macos/queue024.py keluar 0. Kelima jeda 1,224, 2,344, 4,479, 8,231 dan 16,374 detik. Tidak ada perubahan produksi sesudah 2bf8e6f pada putaran ini.

Pada putaran kedua, dbg024e memeriksa [BUG-004](bugs/BUG-004.md). Leader memperbaiki penyimpanan debit per file. Uji resume_limit dan ranges dengan proses baru keluar 0, termasuk verifikasi konten sesudah batas detik.

Dev024c (Sol 6.2 high) mengulang queue024.py pada 4e72c95, keluar 0. Seluruh 1.081.344 byte cocok, jeda retry 1,938, 2,850, 4,983, 8,848 dan 16,988 detik. Leader mengulang tools/check.py dan segments.py pada SHA tersebut, keluar 0 dengan hash 4 GiB yang sama.
