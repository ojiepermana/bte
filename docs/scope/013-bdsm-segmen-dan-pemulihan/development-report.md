# 013 · Verifikasi pengembangan

Leader Astra 6.3 menulis spesifikasi, kode dan pengujian di sesi utama. Architect Astra xhigh memetakan worker 010 dan Sol high memeriksa keputusan. Developer Astra high memeriksa implementasi. Penempatan subagent hanya untuk pemeriksaan dan eksekusi. Basis desain d724274 pada main. macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6. Semua profil SQLite berada di direktori sementara privat.

| Kriteria | Uji dan pengamatan | Keluar |
|---|---|---|
| AC-1 | python3 -B tests/macos/segments.py pada implementasi awal. Tujuh respons untuk 6.291.473 byte dengan dua koneksi. 4.097 respons tanpa tumpang tindih untuk 4.294.967.313 byte, puncak lima pada percobaan pertama. SHA256 598ed4806786fa423bd802d9dee7bc5ae76592536700bcae63b5e5523553f1c1. Pada 18 pekerjaan di dua host, 16 aktif dan sisanya masuk sesudah batal. | 0 |
| AC-2 | Server mengirim 200, revisi berbeda, batas salah, total salah, encoding berbeda, badan pendek, login dan 416 untuk bagian hilang. Sesudah setiap percobaan isi parsial identik. Dengan cakupan lengkap 777 byte, 416 dan ETag sah menghasilkan file yang benar. | 0 |
| AC-3 | SIGKILL setelah bagian akhir tersimpan. Hanya celah 1 MiB diminta. Penggantian direktori, pencabutan izin dan simulasi tidur menahan tulis. Pemulihan memerlukan folder asli dan bukti sumber. Setiap bagian selesai diikuti fsync dan commit. Aliran tunggal memiliki ambang waktu dan byte. | 0 |
| AC-4 | Dua pilihan di panel Kelola melalui AX, satu diterapkan dan satu dilewati dengan alasan. Jeda bertahan lintas restart. Batal saat koneksi tertahan selesai dalam dua detik. Uji simpan dan bersihkan memeriksa file dan reservasi. | 0 |
| Regresi | python3 -B tests/macos/download.py dan python3 -B tests/macos/worker.py sebelum perbaikan 004 dan 005. Respons 200, ukuran tidak diketahui, simulasi disk penuh, TLS, crash publikasi, migrasi, IPC dan jendela lulus. | 0 |
| Integrasi | python3 tools/check.py pada a1947d4. Semua target, 33 uji BTE, tanpa temuan lint. | 0 |

Debugger Sol high membantu melacak [nama SDK](bugs/BUG-001.md), [jalur folder](bugs/BUG-002.md) dan [driver AX](bugs/BUG-003.md). Pemeriksaan pertama Developer menemukan [login tanpa tipe](bugs/BUG-004.md) dan [versi progres](bugs/BUG-005.md). Uji terarah mengonfirmasi perbaikan keduanya. Profil uji memakai jalur pendek karena batas panjang soket Unix.

Developer kedua menjalankan python3 -B tests/macos/segments.py pada a1947d4. Semua kasus termasuk kedua regresi lulus, exit 0. Transfer besar memakai puncak empat koneksi dengan hash identik.

## Perbaikan setelah review pertama

Reviewer Sol memblokir ade8aff. Developer ketiga memeriksa cb4df54 setelah perbaikan [BUG-006](bugs/BUG-006.md), [BUG-007](bugs/BUG-007.md) dan [BUG-008](bugs/BUG-008.md). python3 -B tests/macos/segments.py dan python3 tools/check.py lulus, exit 0. Kedua jalur lanjut menjaga 2.000 byte saat tidur dan worker tetap siap. Dua slot jeda menerima antrean baru. Batal tetap tersedia saat folder hilang dan dua restart menyisakan bagian yang dipilih. Isi biner cocok, dokumen login ditahan. Probe laju menunjukkan ambang 5 persen setelah dua detik, penarikan slot tanpa manfaat dan batas delapan. Transfer besar memakai puncak lima koneksi dan hash sama.

## Perbaikan setelah review kedua

Sumber f24432f menutup [BUG-009](bugs/BUG-009.md). Developer keempat menjalankan python3 -B tests/macos/segments.py. Respons 200 dan 206 yang terbelah gagal terbit dengan aman. File biner tetap identik. Puncak empat koneksi pada 4.097 rentang, SHA256 sama. Leader menjalankan python3 tools/check.py dan python3 -B tests/macos/download.py. Ketiganya keluar 0.

## Perbaikan setelah review ketiga

Sumber 0553454 menutup [BUG-010](bugs/BUG-010.md). Developer kelima menjalankan python3 -B tests/macos/segments.py. Saat tujuan kembali tersedia retry manual menghasilkan satu artefak tanpa GET tambahan. Puncak empat koneksi pada transfer besar. Leader menjalankan python3 tools/check.py dan python3 -B tests/macos/download.py. Ketiganya keluar 0.
