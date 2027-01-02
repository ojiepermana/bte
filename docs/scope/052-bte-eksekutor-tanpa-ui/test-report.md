# 052 · Uji eksekutor tanpa UI

Tester independen menjalankan [spesifikasi 0011](../../specs/bte/0011-eksekutor-tanpa-ui.md) pada cabang `main` di BTE, revisi `d9547ca19a6db9460e0693aad312dea47dc96719`. Lingkungan memakai macOS 27.3.1 arm64, Python 3.9.6 dan Blood 0.0.23. Setiap perintah berjalan dari root dengan `umask 077`. Probe memakai data sintetis dan SQLite dalam direktori sementara privat.

## Hasil lokal

| Perintah | Kode keluar | Hasil pengamatan |
| --- | --- | --- |
| `python3 tools/check.py` | 0 | Seluruh 44 uji BTE lulus secara luring. Keempat target lulus pemeriksaan dan lint tanpa temuan. BDSM, BTFS dan probe berhasil dibangun. |
| `python3 -B tests/macos/executor.py` | 0 | [Probe lintas proses](../../../tests/macos/executor.py) melaporkan PASS untuk keempat kriteria di bawah. |
| `python3 -B tests/macos/control.py` | 0 | Uji menolak versi usang dan ID yang bentrok. Jeda bertahan setelah jurnal dibuka ulang. Tiga skenario SIGKILL saat publikasi mempertahankan sumber dan berkas parsial milik pihak lain. |
| `python3 -B tests/macos/journal.py` | 0 | Titik putus `before`, `flushed` dan `committed` menghasilkan progres unik 0, 0 dan 72. Satu dari dua tujuan sudah terverifikasi. Hanya tujuan 1 berlanjut dari 72/100 dan sumber tetap utuh. |

## Bukti penerimaan

| Kriteria | Hasil yang diharapkan | Pengamatan |
| --- | --- | --- |
| AC1 | Satu rute bertahan setelah proses berganti | Saat klaim lokal dan kirim bersaing, satu menang dan satu ditolak. Pada kasus lokal, pengiriman dan penerimaan ditolak. Saat kirim menang, klaim lokal ditolak. |
| AC2 | Balasan hilang menahan lokal sampai ada bukti | Proses berhenti sebelum commit dengan kode 71. Jurnal agent kosong dan pengirim bertahan di `uncertain`. Setelah commit dan keluar dengan kode 72, koneksi baru membaca `((42, 9, 7), "accepted")` sebelum pengiriman ulang. Retry memberi bukti identik. Hilang kontak sesudah konfirmasi mempertahankan `accepted`. |
| AC3 | Hanya pemilik sah dengan permintaan dan versi yang cocok dapat melanjutkan | Probe menolak revisi 10 untuk ID 42, agent 8, akses mandiri yang dicabut dan versi 0 saat versi aktif 1. Pengirim juga menolak bukti ID 43. |
| AC4 | Satu hasil pulih setelah pengirim kembali | Saat basis data pengirim disembunyikan, proses yang berhenti sebelum commit menyisakan `accepted`. Dua pelaksana berikutnya menghasilkan satu `finished` dan satu `denied`. Jurnal memuat satu pekerjaan. Tujuan 2 dan 3 masing masing memuat satu salinan `ABCD`, sama dengan sumber. Setelah tersambung, bukti versi 1 mempertahankan hasil versi 2 dan klaim lokal tetap ditolak. |

## Kualifikasi eksternal TF27

[Scope 059](../059-btfs-agent-jarak-jauh.md) milik BTFS masih perlu menguji akses mandiri agent melalui jaringan terautentikasi, kelanjutan pekerjaan saat laptop fisik mati dan pemulihan riwayat saat laptop tersambung kembali. Bukti lokal 052 mencakup proses terpisah dengan jurnal pengirim yang dibuat tidak tersedia.

## Regresi tambahan oleh Leader

Semua perintah berikut keluar 0. Tiga regresi pertama berjalan pada e125c5c. Perbandingan Git dengan d9547ca memastikan input build, host, probe dan skrip regresi tersebut identik. Perubahan uji AC2 sesudahnya hanya memengaruhi runner executor.py yang diuji kembali pada d9547ca.

| Perintah | Hasil |
|---|---|
| `python3 -B tests/macos/workspace.py` | Dua salinan HEAD bersih, empat target lulus pada keduanya. Injeksi sintaks salah terdeteksi pada BDSM, BTFS dan inti mandiri. Host saudara tetap lulus |
| `python3 -B tests/macos/verify_dependencies.py` | Tiga uji dependensi lulus |
| `python3 -Bu tests/macos/verify.py` | 50/50 uji workspace, 100 referensi probe ke BTE. Restart memulihkan 101 dan 202. Basis rusak ditolak. Kedua host mencapai AX complete |
| Percobaan sementara pada d9547ca dengan ProcessPoolExecutor | Sepuluh direktori privat terpisah. Tiap kasus memanggil deliver empat kali secara paralel lalu FINISH empat kali. Semua 40 penerimaan mengembalikan accepted. Sepuluh penyelesaian menang, 30 ditolak, semua klaim lokal ditolak |

Pemeriksaan negatif tambahan pada runner dengan `python3 -BO tests/macos/executor.py` keluar 1 sesuai harapan. Mode optimasi menonaktifkan asersi sehingga runner sengaja menolak eksekusi.

## Integrasi 052 pada main

Hasil di atas berasal dari arsip. Pada integrasi, Leader menjalankan regresi berikut dari root dengan umask 077. Semua keluar 0. Pohon sumber 922cd55f menjadi d51e835 dan tetap identik pada a681b57. Data sintetis berada di direktori privat.

| Perintah | Bukti integrasi |
|---|---|
| `python3 tools/check.py` | 49/49 uji inti tanpa cache, pemeriksaan dan lint empat target serta build tiga biner berhasil |
| `python3 -Bu tests/macos/workspace.py` | Dua salinan d51e835 bersih. Injeksi kegagalan sintaks pada kedua host dan BTE mandiri terdeteksi sesuai harapan |
| `python3 -B tests/macos/verify_dependencies.py` dan `python3 -Bu tests/macos/verify.py` | Tiga pemeriksaan dependensi, 55/55 uji workspace, 103 referensi probe ke BTE. Kedua aplikasi memulihkan penanda 101 dan 202 serta mencapai AX complete |
| `python3 -Bu tests/macos/gcs.py --large` | Loopback 127.0.0.1, AC1 sampai AC5 GCS lokal. Restart pada 4.294.967.296 byte, sisa sembilan byte dan CRC32C penuh cocok. Tidak mengesahkan akun atau layanan GCS nyata |

Tester independen pada a681b57 memakai `BLOOD_NO_VERDICT_CACHE=1` dan umask 077. Keempat perintah keluar 0.

* `blood test` meluluskan 55/55 tanpa uji terlewat.
* `python3 -B tests/macos/executor.py` meluluskan AC1 sampai AC4. Satu rute menang. Kehilangan balasan menahan lokal dan bukti persisten pulih. Identitas, revisi, akses dan versi salah ditolak. Ketika pengirim luring, satu pelaksana menang dan tiap tujuan mendapat satu salinan ABCD. Bukti lama mempertahankan hasil akhir.
* `python3 -B tests/macos/control.py` meluluskan sepuluh skenario.
* `python3 -B tests/macos/journal.py` melanjutkan hanya tujuan 1 pada 72/100 dan mempertahankan sumber.

Kualifikasi TF27 fisik tetap terbuka di 059. Tidak ada perubahan terhadap kualifikasi eksternal 023 atau aktivasi produksi.
