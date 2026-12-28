# Verifikasi pengembangan 010

Utas utama Astra menulis implementasi dan pengujian sesuai [0002](../../specs/bdsm/0002-unduhan-pertama.md). Pengujian memakai Apple Silicon, Blood 0.0.23, server loopback dan profil sementara privat. Jendela dan proses memakai binary dari workspace.

| Kriteria | Pemeriksaan | Hasil |
|---|---|---|
| AC-1 | Panel AppKit dari Blood UI, tiga baris dan IPC duplikat | Dua file 262144 byte, satu baris salah dilewati, ID lama 1 diminta sebelum salinan |
| AC-2 | GET 200 lambat, tanpa panjang, HTTP tanpa izin, sertifikat lokal tak dipercaya dan redirect ke port berbeda | 2000 byte terbaca dari bagian aktif. HTTP perlu izin. Nol permintaan pada server tujuan redirect dan handler TLS. UI membedakan bukti transport dari SHA256 penerbit |
| AC-3 | Panjang kurang, 206, digest salah, kegagalan tulis tersimulasi, rentang hilang, isi hasil diganti | Tidak ada artefak terdaftar, evaluasi atau rencana. Bukti berubah menahan pemulihan |
| AC-4 | SIGKILL sesudah verifikasi, rename dan evaluasi, masing masing dua restart | Satu evaluasi, nol GET ulang. Slot direbut tetap berisi data lama. Atribut karantina terbaca lewat xattr. Hapus riwayat mempertahankan file |

Uji awal dari IPC ke file berisi 5 byte berhasil. Python bawaan tidak menyediakan os.getxattr. Runner memakai xattr sistem untuk menguji atribut nyata. Perintah python3 tools/check.py lulus di empat target, termasuk 23 tes inti. Skrip tests/macos/download.py menguji Buka lokasi sampai pemeriksaan bukti tanpa membuka Finder pada profil sementara. Probe AppKit mengisi kontrol dan menekan tombol hanya di proses uji.

Subagent Developer menjalankan download.py dan worker.py dengan exit 0. Regresi mencakup 400 transisi dan migrasi sampai v3. Temuan [BUG-001](bugs/BUG-001.md) diperbaiki di utas utama. Pengujian ulang download.py keluar 0 termasuk penghentian keempat setelah pelepasan hak dan kegagalan registri. Clang dengan Wall, Wextra, Werror dan pemeriksaan sintaks lulus untuk adapter yang berubah.

## Perbaikan setelah review 6360e09

[BUG-002](bugs/BUG-002.md) sampai [BUG-006](bugs/BUG-006.md) diuji di utas utama. python3 tests/macos/download.py keluar 0. Pendaftaran dan pelepasan yang terputus pulih sebelum pemeriksaan global. Dua restart mempertahankan hak pekerjaan lama. Slot yang direbut hanya menahan satu pekerjaan, sedangkan unduhan independen selesai. Jeda mempertahankan 1000 byte dan menawarkan unduhan baru saat aliran hilang. Pembacaan ulang 4096 byte per langkah saat uji tetap melayani status dan GET kedua. Penolakan slot tidak meninggalkan bagian baru. Cadangan v2 dan pemulihan migrasi v3 lulus. python3 tools/check.py bdsm dan python3 tests/macos/worker.py keluar 0 sebelum penyesuaian urutan terakhir.

## Buka lokasi

Sesudah review kedua, Developer baru menjalankan python3 tests/macos/download.py dengan exit 0. Dalam tiga probe terpisah terhadap hasil 32 MiB, reveal dan status serentak selesai dalam 132,08 ms, 101,52 ms dan 74,85 ms selama GET kedua aktif. Pengganti berukuran sama ditolak. Pemilihan Finder dilewati oleh profil uji.
