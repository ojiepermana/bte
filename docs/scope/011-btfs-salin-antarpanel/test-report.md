# Uji penerimaan 011 · Salin antarpanel

**Lulus untuk AC-1 sampai AC-4** pada `main` di `b62052e`. Sejak tinjauan `099f10c` hanya dua dokumen berubah. Pohon kerja bersih sebelum pengujian. Seluruh perintah berjalan dari root pada sesi grafis macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6, Clang 21.0.0 dan SQLite 3.54.0. Runner menempatkan SQLite di direktori sementara privat dan membuat profil worker dengan mode 0700.

## Eksekusi

| Perintah | Kode keluar | Pengamatan |
|---|---|---|
| `python3 -B tests/macos/panels.py` | 0 | Jendela AppKit, IPC, worker dan salinan nyata lulus. Migrasi v2 ke v3 mempertahankan kunci profil. |
| `python3 -B tests/macos/file_worker.py` | 0 | Enam peluncuran memakai satu worker. Dua jendela, penggantian worker, restart, pemulihan dan tiga titik interupsi migrasi lulus. |
| `python3 tools/check.py` | 0 | BTE 23/23 tanpa cache putusan. Pemeriksaan dan lint empat target serta build BDSM, BTFS dan probe lulus. |
| `python3 tests/macos/workspace.py` | 0 | Dua klon HEAD lulus dan tetap bersih. Tiga galat sintaks yang sengaja disisipkan pada salinan kedua menghasilkan kode 1 sesuai harapan. Host lain dan inti mandiri tetap lulus. |
| `python3 tests/macos/verify.py` | 0 | Blood 27/27 termasuk 26 hasil cache. Probe, restart, penolakan SQLite rusak dan jurnal lulus. Kedua host menyelesaikan pemeriksaan aksesibilitas. |

## Bukti per kriteria

| Kriteria | Harapan | Pengamatan |
|---|---|---|
| AC-1 | Arah mengikuti panel aktif dan keadaan pulih tanpa salinan tambahan. | Posisi 230 bertahan saat berpindah tab. Setelah tukar dan buka ulang, panel kanan aktif dengan posisi 255, baris terpilih, filter, urutan terbalik, indeks riwayat, bookmark dan pasangan tersimpan. Tujuan berisi satu hasil. Jendela lama terputus ketika worker berganti. |
| AC-2 | Tombol, ⌘K dan seret membuka tinjauan yang sama. Pekerjaan bertahan saat tab ditutup. | Driver membatalkan kartu dari ⌘K, menolak seret ke panel sendiri lalu menyetujui seret ke kiri. Pada kasus tombol, driver menutup tab asal saat laci menampilkan Menyalin. Satu tab tersisa dan hasil mencapai Terverifikasi dengan isi cocok. |
| AC-3 | Simulasi menjaga data dan menahan persetujuan jika syarat berubah. | Tujuan tetap kosong, registri belum terbentuk, tabel pekerjaan kosong dan ruang kerja identik setelah simulasi. Revisi dengan panjang sama, hard link, symlink, izin 0500, kapasitas 10 byte, direktori pengganti, konflik baru dan slot yang dipesan menahan persetujuan. Nama bernomor tepat 255 byte diterima dan dua yang lebih panjang ditolak. |
| AC-4 | Satu persetujuan memberi satu hasil utuh dan bukti per file setelah restart. | Seluruh 3.072.256 byte sumber dan hasil bernomor cocok dengan data awal. SHA256 tersimpan cocok dengan hasil Python. File pesaing tetap utuh. Pemakaian ulang token pada versi yang sama ditolak dan hanya satu pekerjaan tercatat. SIGKILL sebelum publikasi menyisakan status interupsi tanpa penerbitan otomatis. |

Probe tambahan `python3 -B -` keluar 0. Untuk mengulang, gunakan `fixture` dan `Profile` dari `tests/macos/panels.py` dalam direktori sementara privat. Pindahkan berkas contoh ke kanan, kosongkan pilihan kiri, pilih berkas di kanan dan tetapkan `active=1`. Simpan, periksa arah dan kedua folder pada pratinjau, lalu konfirmasi sekali. Setelah worker dimulai ulang, satu baris laci memuat tujuan lengkap di kiri dan status Terverifikasi. Isi kedua berkas dan keadaan panel cocok dengan masukan. Pemeriksaan integritas SQLite dan kunci asing lulus.

## Batas bukti

Driver mengoperasikan kontrol AppKit dengan peristiwa keyboard dan objek seret lokal. Kapasitas rendah memakai batas uji. Pemeriksaan teks kartu di `apps/btfs/panels.m` mencakup akun lokal, arah, jumlah, byte, nama, izin, konflik, kebutuhan ruang, baca balik, biaya yang belum diketahui dan syarat perangkat aktif. Driver memeriksa tindakan pada kartu. Keterbacaan semua baris secara visual dan kedaluwarsa setelah lima menit belum diuji langsung. Seluruh perintah selesai tanpa kegagalan tak terduga.

## Pemeriksaan visual tambahan

Sesudah pengujian Tester, Astra membuka kartu melalui tombol pada build yang sama dengan driver sementara dari panels_ui.m. Pemeriksaan tampilan AppKit sebelum menekan tombol konfirmasi memperlihatkan seluruh baris kartu Salin ke kanan pada contoh 3072256 byte, termasuk biaya lokal belum diketahui dan syarat laptop aktif. Profil dan gambar sementara dihapus setelah pemeriksaan. Kedaluwarsa lima menit diperiksa di kode saja.
