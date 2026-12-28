# Verifikasi 007 · 758df4e

Leader Astra menulis implementasi dan tes di sesi utama. Developer Sol high mengonfirmasi jalur awal dan menunjukkan perlunya menghubungkan keputusan akhir ke Blood. CopyProbe kini memanggil probe.main integrity melalui proses lokal. Hanya ukuran, waktu dan kategori perbandingan melewati argumen. Identitas versi yang stabil diperiksa di Swift dan disimpan di jurnal privat. Inti memakai referensi yang berlaku untuk satu pengamatan.

Pada macOS 27.3.1 arm64, Swift 6.4.4 dan Blood 0.0.23, seluruh perintah berikut keluar 0.

| Pemeriksaan | Bukti teramati |
|---|---|
| `python3 tools/check.py` | Empat target PASS, lint bersih, 23/23 tes Blood termasuk ETag multipart dan versi salah |
| `BTE_LARGE=1 python3 tests/macos/local_copy.py` AC-1 | Daftar dan salin kosong serta biner. cmp cocok pada 4294967299 byte. RSS puncak verify 12255232 byte sesudah [perbaikan](bugs/BUG-001.md) |
| Perintah yang sama, AC-2 | SIGKILL saat tulis dan flush mulai ulang dari nol. Checkpoint mempertahankan 16777216 dari 17825805 byte. Batas ruang kurang satu byte menahan. Parsial rusak, pendek, tertukar, bertaut, sumber berubah dan hak hilang tertahan. Niat sebelum rename tetap menunggu. Adopsi sekali sesudah rename mempertahankan inode |
| Perintah yang sama, AC-3 dan AC-4 | hashlib cocok dengan bukti SHA256 penuh dan versi akhir. Tanpa izin, hanya ukuran. Persetujuan berikutnya tidak menulis ulang. Satu byte salah terisolasi, objek asing dan versi berubah tertahan. Sumber utuh |
| `python3 tests/macos/reservations.py` | Empat kelompok reservasi, konflik dan publikasi lulus |
| `python3 tests/macos/journal.py` | Pemulihan 72/100 hanya untuk tujuan kedua, sumber tetap ada |

Batas ruang diuji dengan kuota contoh di atas pemeriksaan kapasitas OS. Interupsi mematikan proses nyata. Pengujian tidak memutus daya Mac.

Developer Sol medium memeriksa 758df4e secara independen. Uji standar 128 MiB mencapai RSS 10698752 byte. Uji besar mencapai 12173312 byte. Keduanya cocok dengan cmp dan lulus bersama 23 tes inti.

## Tindak lanjut review 947f6f0

`python3 tools/check.py bte` dan `python3 tests/macos/local_copy.py` keluar 0. Tiga bukti tanpa waktu, referensi sumber atau versi sah tertahan. Uji SIGKILL pada jam tetap melanjutkan di 16777216 byte. Dengan kenaikan 0,5 detik tiap blok, proses melanjutkan di 4194304 byte. Keduanya memeriksa isi prefiks sebelum menulis sisanya. Pada salinan sementara dengan ambang sengaja diubah menjadi 200 detik, uji timer gagal tepat pada 16777216 alih alih 4194304. [BUG-002](bugs/BUG-002.md) tertutup.

## Regresi probe

Tester pertama meluluskan empat perintah pada a582ffb dan workspace.py lulus pada dua salinan. Pemeriksaan tambahan verify.py gagal karena hitungan lama. [BUG-003](bugs/BUG-003.md) menjelaskan perbedaan. Sesudah koreksi, `python3 tests/macos/verify.py` keluar 0 dengan 27 lulus termasuk 26 dari cache, 45 referensi, skipped=0, restart 101 dan 202 serta dua AX complete.
