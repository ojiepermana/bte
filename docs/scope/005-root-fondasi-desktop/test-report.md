# Penerimaan desktop 005

Main `b59b1cb30a8c7e0cce325e1aaa09ad7c9ee729ea`, macOS 27.3.1 arm64, Blood 0.0.23 dan Python 3.9.6. Seluruh peluncuran SQLite menggunakan direktori sementara privat.

## Eksekusi 28 Desember 2026

Leader memeriksa hasil perintah Tester pertama pada SHA yang sama. Waktu selesai dalam UTC.

| Perintah | Selesai | Keluar | Hasil |
|---|---|---|---|
| `BLOOD_NO_VERDICT_CACHE=1 blood test desktop` | 09:01:15 | 0 | Empat tes dieksekusi, empat lulus, tidak ada yang dilewati. |
| `python3 tools/check.py` | 09:01:34 | 0 | BTE, BDSM, BTFS dan workspace lulus. Seluruh 19 tes BTE lulus. |
| `python3 tests/macos/workspace.py` | 09:04:47 | 0 | Empat target lulus pada dua klon bersih. Kerusakan sintaks yang sengaja disisipkan menggagalkan masing masing target sesuai harapan. Host saudara tetap lulus. BTE juga lulus tanpa UI. |
| `python3 tests/macos/verify.py` | 09:06:14 | 0 | 23 tes lulus termasuk 19 dari cache. Nilai restart 101 dan 202, jurnal pulih pada 72 dari 100. Dua AX complete dan PASS. |

Setelah empat perintah selesai, perhitungan tambahan Python gagal saat mengurai nilai. Tester pertama berhenti sebelum menulis laporan. Leader menghitung rasio dari palet sRGB secara terpisah dan memeriksa kembali hasil empat perintah.

## Konfirmasi Tester baru

Pada b59b1cb, `BLOOD_NO_VERDICT_CACHE=1 blood test desktop` dan `python3 tests/macos/desktop.py` keluar 0. Empat tes lulus, kedua host mencapai AX complete.

* AC-1 lulus. Tab menampilkan fokus di kesepuluh aksi pada kedua tema. AppKit membaca nama, peran dan status. Spasi memulai dan menjeda.
* AC-2 lulus. Kontras terendah 7,86 banding 1. Teks besar dan status muat pada 800 × 400. Minim gerak menghentikan indikator.
* AC-3 lulus. Jumlah baris 12, 9 dan 4 mengikuti tinggi baris dan jendela. Navigasi mencapai 100000 tanpa membuat seluruh daftar.
* AC-4 lulus. Uji batas waktu 200, 500 dan 1000 ms melindungi nilai terakhir. Navigasi dan jeda tetap bekerja selama pembaruan.

[Bukti per aksi](development-report.md) dan [driver AppKit](../../../tests/macos/desktop.m). Pengujian memeriksa antarmuka aksesibilitas, tanpa mendengarkan VoiceOver. B01 penuh dengan worker produk masih terpisah.
