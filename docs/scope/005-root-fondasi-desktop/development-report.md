# Pengembangan dan verifikasi 005

Pada main, Leader Astra menulis spesifikasi dan kode di sesi utama. Architect memeriksa draf dan menemukan tiga keputusan yang belum jelas. Spesifikasi 5ed3f7d menetapkan batas piksel, penerbitan sampel tertunda dan pemeriksaan AppKit dalam proses. Implementasi dc727bc dan tes e2310fb mempertahankan Blood 0.0.23 serta package.lock.

## Pemeriksaan nyata

Pada macOS arm64, `python3 tests/macos/desktop.py` membuka kedua biner di direktori privat dan keluar 0. Sebelum memperluas UI, driver membaca penanda 11 dan 22 lewat AXStaticText lalu menekan Tutup di masing masing proses. Driver memakai antrean NSApp karena mengirim langsung ke NSWindow melewatkan pemrosesan tombol Blood. Pengujian akhir menghasilkan dua baris AX complete.

| Kontrak | Hasil |
|---|---|
| AC-1 | Tab memilih Mulai dan Spasi menghasilkan Jeda serta Berjalan. Fokus bertahan selama navigasi dan pembaruan. Spasi berikutnya memberi Mulai dan Dijeda. AppKit menemukan 10 tombol bernama, mengaktifkan pilihan dan menutup masing masing host. Scene memeriksa fokus terlihat di 10 tombol per tema. |
| AC-2 | Rasio luminans tinta dan latar 16,73. Aksen terang 7,86 dan gelap 9,46 terhadap latar. Teks 15 menjadi 20 poin, tinggi AXRow 36 menjadi 48. Minim gerak meniadakan indikator berkedip. |
| AC-3 | Pada 900 × 640, AXList berisi baris 1 sampai 12, kemudian 1 sampai 9. Tengah menampilkan 50001 sampai 50009. Berikutnya dari 50010, Sebelumnya dari 50001, Akhir sampai 100000. Rentang kosong dan irisan sebagian diuji terpisah. |
| AC-4 | Pada kedua host, 1%, 120 KiB/dtk dan 20 detik menjadi 8%, 123 KiB/dtk dan 19 detik di akhir daftar. Status Dijeda langsung muncul. Uji deterministik mengirim 199 sampel lalu berhenti. Hanya nilai terakhir terbit pada 200, 500 dan 1000 ms. |

`blood check desktop`, `blood lint desktop` dan `blood test desktop` keluar 0, tanpa temuan lint dan dengan empat tes lulus. Uji AX menggunakan API pembaca layar pada jendela nyata. Suara VoiceOver tidak diperiksa. Pengujian ini tidak mengesahkan B01 dengan worker.

Developer Sol high memvalidasi e2310fb tanpa perubahan. `python3 tools/check.py` keluar 0 pada empat target dengan 19 tes BTE. Pengulangan tanpa cache meluluskan empat tes desktop dan kedua peluncuran AX.

## Verifikasi ulang b5a72e6

Setelah [BUG-001](bugs/BUG-001.md), Leader dan subagent Developer baru mengulangi uji desktop. Di kedua host teks 20 poin muat pada ukuran minimum 800 × 400. Page Down, Page Up, End dan Home menghasilkan baris 5 sampai 8, 1 sampai 4, 99997 sampai 100000 dan 1 sampai 4. Saat dijeda, nilai terakhir yang teramati pada pengulangan Leader ialah 15%, 126 KiB/dtk dan 17 detik. Kedua proses mencapai AX complete. Empat tes desktop tanpa cache, pemeriksaan dan lint desktop serta empat target tools/check.py lulus dengan kode 0.
