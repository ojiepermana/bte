# Uji lokal 053 · Adapter tahap akhir · Arsip 4cd0a0c

Tester independen Codex, tugas adapters, repositori BTE cabang main. Basis dan perubahan diperiksa dengan `git merge-base 0dc2b69 6a216e9` dan `git diff --stat c395d23..6a216e9`. Basis 0dc2b69 dan sumber yang [disetujui](review-report.md) pada c395d23. HEAD 6a216e9 hanya menambah laporan review di atas sumber itu. Pohon kerja bersih saat pengujian dimulai.

## Eksekusi

macOS 27.3.1 arm64, Python 3.9.6 dengan asersi aktif, Blood 0.0.23. Perintah dijalankan dari akar integrasi 053. [Fixture P2](../../../tests/macos/p2.py) memakai direktori sementara privat, 65.792 byte sintetis dan port dinamis pada 127.0.0.1. [Probe](../../../tests/macos/P2Probe.swift) menghubungkan Swift dengan kebijakan Blood melalui proses terpisah. MEGA memakai simulasi panggilan SDK. Tiga adapter REST memakai HTTP lokal.

| Perintah | Harapan | Pengamatan | Kode keluar |
|---|---|---|---|
| `python3 -Bu tests/macos/p2.py` | Periksa tipe tanpa flag kualifikasi, kompilasi dengan flag lalu uji empat layanan | swift, sharepoint, box dan mega masing masing mencetak `AC1..AC4 local OK`. | 0 |
| `python3 tools/check.py` | Periksa semua target, uji inti dan bangun konsumen | BTE, BDSM, BTFS dan workspace lolos. Blood memakai cache sementara saat cache pengguna tidak dapat ditulis. | 0 |
| `python3 -B tests/macos/control.py` | Pertahankan kendali dan rekonsiliasi setelah restart | Sepuluh keluaran PASS mencakup pemutaran ulang, tiga hasil SIGKILL, batal terlambat, antre ulang, batas bilangan, pengambilalihan, jadwal dan lalu lintas. | 0 |

## Hasil menurut [spesifikasi 0012](../../specs/bte/0012-adapter-p2.md)

| AC | Harapan lokal | Pengamatan P2 | Batas kualifikasi akhir |
|---|---|---|---|
| AC1 | Tolak izin tidak lengkap dan profil luar sebelum efek | Nol permintaan untuk grant kedaluwarsa, akar bersama, hak hilang dan alamat luar. Pemulihan tertahan ketika profil berubah, termasuk pindah layanan. | Pemilik tenant perlu membuktikan hak penggunaan serta memberi, mencabut dan memperbarui izin minimum di sandbox. MEGA membutuhkan SDK, dependensi dan kunci aplikasi yang disetujui. |
| AC2 | Daftar lengkap dan salinan sesuai revisi | Dua entri dan isi cocok. Halaman rusak, duplikasi, perubahan revisi dan ukuran berlebih menghalangi salinan. Swift menerima daftar 204 dan menahan 200 kosong, manifest statis, manifest dinamis dan ETag berubah. | Dengan konektor dan akun uji tiap penyedia, ulangi daftar dua halaman, pengalihan atau callback resmi serta perubahan revisi saat baca. |
| AC3 | Buat hanya objek baru dan periksa seluruh isi | Konflik 409 diikuti hasil tertahan dengan satu percobaan. SHA256 cocok setelah baca balik. Kerusakan satu byte menghasilkan isolated dua kali dengan satu percobaan tulis. Swift berhasil membuat objek pertama setelah 204. | Dengan izin biaya baca balik dan ruang eksklusif, uji pembuatan bersamaan, lalu cocokkan ID, isi, riwayat versi dan objek tersisa. |
| AC4 | Hentikan proses, hormati pembatalan dan cegah pengiriman ulang | Kunci aktif menahan akses. SIGKILL setelah niat menghasilkan nol pembuatan saat pemulihan. Sesudah tanda terima, bukti tetap sama pada pengulangan. Setelah balasan hilang, dua pemulihan menjaga satu percobaan. Swift memerlukan penanda operasi yang cocok dan akar eksklusif. Tiga layanan lain tetap held. Pembatalan sesi SharePoint dengan atau tanpa balasan menghasilkan nol PUT setelah dua pemulihan. | Pada sandbox terpisah, putus respons akhir, kedaluwarsakan sesi dan mulai ulang dua kali. Bersama operator, periksa riwayat versi dan efek yang belum pasti sebelum pembersihan. |

Kualifikasi eksternal setiap layanan tetap terbuka menurut [matriks scope](../053-bte-adapter-tahap-akhir.md#gerbang-per-ac-untuk-masing-masing-layanan). Hasil lokal berlaku untuk pengembangan hilir. Aktivasi produksi tetap tertutup.

## Uji independen pada integrasi main · fde21d2

Tester Codex memeriksa `git diff --stat bd08f7a..fde21d2` dan `git diff --check bd08f7a..fde21d2` (keduanya keluar 0). Sejak sumber 51f5dff hanya laporan review yang berubah pada HEAD. Seluruh uji memakai `umask 077`, `BLOOD_NO_VERDICT_CACHE=1` dan data sintetis. SQLite berada di direktori sementara privat. P2 memakai port dinamis 127.0.0.1 untuk tiga layanan REST dan simulasi SDK MEGA.

| Perintah | Hasil | Kode keluar |
|---|---|---|
| `python3 -Bu tests/macos/p2.py` | Swift, SharePoint, Box dan MEGA masing-masing mencetak `AC1..AC4 local OK`. | 0 |
| `blood test` | 55 dari 55 lulus, tanpa uji terlewat. | 0 |
| `python3 -B tests/macos/control.py` | 10 PASS termasuk SIGKILL saat publikasi, batal dan pengambilalihan. | 0 |
| `python3 -B tests/macos/executor.py` | 4 PASS untuk rute eksklusif, balasan hilang, permintaan tetap dan pemulihan riwayat. | 0 |

| AC | Bukti integrasi lokal | Kualifikasi tertunda per layanan |
|---|---|---|
| AC1 | Izin hilang atau kedaluwarsa dan alamat luar menghasilkan nol permintaan. Perubahan layanan menahan pemulihan. | Verifikasi hak penggunaan, pencabutan dan pembaruan grant di tenant uji serta SDK dan kunci MEGA. |
| AC2 | Dua objek terdaftar, salinan biner cocok. Halaman terputus atau revisi berubah mencegah salinan. | Ulangi dua halaman dan perubahan versi saat baca melalui pengalihan atau callback resmi. |
| AC3 | Konflik dan korupsi satu byte masing-masing membatasi tulis ke satu percobaan. SHA256 seluruh isi cocok pada jalur berhasil. | Uji bentrok serentak di ruang eksklusif dengan izin biaya baca balik dan periksa riwayat versi. |
| AC4 | Setelah respons hilang dan dua pemulihan, jumlah percobaan tetap satu. Batal saat sesi SharePoint mencegah PUT. | Putus respons dan kedaluwarsakan sesi di sandbox, mulai ulang dua kali lalu periksa efek bersama operator. |

[Gerbang eksternal](../053-bte-adapter-tahap-akhir.md#gerbang-per-ac-untuk-masing-masing-layanan) tetap terbuka untuk keempat layanan. Status fitur 0/1 dan aktivasi produksi tertutup.
