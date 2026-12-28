# Verifikasi pengembangan 011

Astra menulis [spesifikasi](../../specs/btfs/0002-salin-antarpanel.md), kode dan pengujian pada utas utama. Architect memeriksa batas 007 dan 009. Pemeriksaan silang Sol memperjelas arah setelah tukar, identitas direktori, volume lokal dan margin ruang. Adapter host menerapkan kontrak salin lokal dengan deskriptor direktori dan registri 006. Contoh Swift 007 mengikat nama direktori tetap sehingga tidak dipanggil dari host.

macOS 27.3.1 arm64, Blood 0.0.23, Clang 21, Python 3.9.6. Profil sementara privat. Kode c50bd3c dan pengujian 441e78f.

| Kriteria | Cara mengulangi | Hasil |
|---|---|---|
| AC-1 | Buka Dua panel, pilih dua folder, tandai, simpan pasangan, tukar, buka ulang | Arah ke kiri, pilihan, tab, filter, urutan, posisi, riwayat dan referensi tersimpan. Tidak ada salinan tambahan |
| AC-2 | Batalkan kartu ⌘K lalu seret ke panel lawan. Lepaskan tab asal setelah persetujuan lewat IPC | Kartu yang sama. Panel sendiri ditolak. Laci menunjukkan hasil meski tab dilepas |
| AC-3 | Bandingkan folder, tabel pekerjaan dan navigasi sebelum dan sesudah simulasi. Ubah isi, hak, folder atau slot | Tidak ada tulisan simulasi. Alias, symlink, ruang terbatas, tujuan dan revisi berubah ditahan |
| AC-4 | Bandingkan byte dan SHA256. Hentikan proses sebelum publikasi. Coba nama yang direbut | 3072256 byte cocok, hasil bernomor, sumber dan pesaing utuh. Tidak ada pengulangan setelah SIGKILL |

python3 tools/check.py keluar 0 di empat target termasuk 23 tes inti. python3 -B tests/macos/panels.py keluar 0 pada jendela dan worker nyata. Driver memakai peristiwa keyboard AppKit dan objek drag lokal pada metode penerima NSTableView. Kapasitas rendah memakai batas uji. Migrasi v2 ke v3 menjaga kunci profil. Clang dengan Wall, Wextra dan Werror bersih setelah perbaikan tipe indeks dan ukuran serta penandaan parameter tak terpakai. [BUG-001](bugs/BUG-001.md) dan [BUG-002](bugs/BUG-002.md) ditutup setelah uji ulang.

Developer Astra menjalankan panels.py dan file_worker.py pada 441e78f, keduanya keluar 0. Untuk menutup celah bukti AC-2, uji tambahan menahan worker pada status Menyalin, menekan tombol Tutup tab di jendela dan memeriksa satu tab tersisa serta hasil Terverifikasi. Setelah [BUG-003](bugs/BUG-003.md), python3 -B tests/macos/panels.py dan python3 tools/check.py btfs keluar 0.

## Sesudah tinjauan pertama

* [BUG-004](bugs/BUG-004.md) menahan nama terpesan sejak simulasi. Uji tambahan pada citra APFS peka kapitalisasi 256 MiB menjalankan copy_case di volume privat. Contoh.bin tetap utuh, contoh.bin mendapat nama bernomor. hdiutil melepas citra sesudah pengujian.
* [BUG-005](bugs/BUG-005.md) menjaga posisi 230 saat tukar langsung. Riwayat dibatasi 64 per tab dan dipangkas jika ukuran melampaui 60000 byte.
* [BUG-006](bugs/BUG-006.md) menolak sesi lama sebelum pengiriman. Driver membekukan jendela, mengganti worker, lalu menekan Tukar panel. Keadaan penerus tetap sama. Keluar global saat panel terbuka mengakhiri proses UI dengan kode 0.

Developer baru mengulangi panels.py dan tools/check.py btfs pada d969be4. Kedua perintah lulus. Uji tambahan pada driver final memeriksa posisi 230 saat pindah tab, lalu 255 saat tukar dan buka ulang. Tombol Salin aktif lagi setelah tab dengan filter melebihi batas bingkai ditutup. python3 -B tests/macos/panels.py keluar 0.

## Sesudah tinjauan kedua

[BUG-007](bugs/BUG-007.md) menutup kedua catatan minor. Uji nama batas dan pengulangan tanpa perubahan versi lulus bersama seluruh panels.py.
