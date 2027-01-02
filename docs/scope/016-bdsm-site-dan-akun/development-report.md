# 016 · Verifikasi pengembangan

## Integrasi pada main

Sumber `21cf3670e0ccdc5edcc1094dd8785ba2ac2a1745`, macOS arm64 dan Blood 0.0.23. Lihat [pemetaan arsip](resume-report.md). Leader Astra menangani integrasi. Subagent Developer Astra high menemukan BUG-005, Debugger Sol high memperbaikinya dan Developer Astra high baru memverifikasi. Model dan effort integrasi diperiksa melalui metadata host. Desain yang dicentang diadopsi.

| Uji privat | Hasil lokal |
|---|---|
| `python3 -Bu tests/macos/site.py` | AC-1, 2 dan 4. Panel asli, dua akun, satu login untuk sepuluh file, callback loopback, penolakan produksi, putus aktif, migrasi terputus dari v4. Setelah perbaikan isolasi Event, dua pengulangan Leader dan satu Developer lulus. [BUG-005](bugs/BUG-005.md) menahan revisi berubah tanpa mengambil isi saat antrean bergerak. |
| `python3 -Bu tests/macos/site.py --100gb` | AC-3 dan 4 sebelum perubahan antrean BUG-005. Parsial sparse sintetis 78 GB, revisi berubah tanpa permintaan, kemudian tepat 22 GB dalam 20.981 rentang dan hash seperti di bawah. Ulangi pada tahap Tester. |
| `python3 -Bu tests/macos/<nama>.py` untuk worker, download, segments, queue024 | Sebelum BUG-005, pemulihan skema 5, UI, TLS lokal, 4.294.967.313 byte dan lima retry lulus. |
| `python3 -Bu tests/macos/workspace.py` dan `python3 -Bu tools/check.py` | Dua salinan HEAD, kegagalan sintaks disengaja tetap terisolasi, semua target lulus. |

Semua perintah tabel selesai dengan kode 0. Dua percobaan sesudah penambahan kasus antrean sempat gagal pada first receipt sebelum isolasi Event. Gate lokal terpisah dari [kualifikasi resmi per AC](../016-bdsm-site-dan-akun.md#gate-pengembangan-lokal). Produksi terkunci. Hasil ini tidak mengesahkan Dropbox atau Keychain nyata.

## Tindak lanjut review pertama

Pada sumber aplikasi yang sama, Leader menambah cakupan di tests/macos/site.py. Perintah `python3 -Bu tests/macos/site.py` keluar 0. Worker membuka folder lewat ID dan meneruskan cursor, menolak halaman lama dan pilihan lintas akun, lalu menerbitkan isi halaman kedua untuk akun yang sesuai. Respons 206 dengan rentang salah, encoding gzip atau revisi metadata berbeda masing-masing mempertahankan 1.048.576 byte, seluruh isi parsial dan catatan segmen tanpa publikasi. Respons yang benar kemudian menyelesaikan transfer. Laporan review pertama tersedia di commit pengujian ini.

## Tindak lanjut review kedua

`python3 -Bu tests/macos/site.py` keluar 0. Dua file kosong memicu dua pemeriksaan metadata tanpa permintaan isi. Hash kosong yang sesuai menghasilkan file nol byte dan hash salah menahan publikasi. Uji juga menolak total Content-Range yang salah serta memeriksa identitas akun setiap permintaan navigasi.

## Arsip sebelum handoff

**Status lama sebelum pemisahan kualifikasi**. Kedua fitur masih memerlukan akses Dropbox resmi. Inspeksi dan pengujian lokal tidak mengesahkan integrasi. Tidak ada akun pribadi, lingkungan produksi, Keychain pengguna atau login Dropbox nyata yang dipakai. Review independen, tahap Tester dan publikasi belum dibuka.

## Lingkungan dan penempatan

Basis main `8c5bb5adfb5ad8ff05c07016f6a3601784dd7717`. Sumber aplikasi dan uji `91863afcdebe957de31b40c7b19b612c013cdda3`. macOS 27.3.1 arm64, Blood 0.0.23, Python 3.9.6, Clang 21.0.0, Swift 6.4.4. Semua contoh SQLite memakai direktori sementara privat. Server Python hanya menerima loopback.

Leader Astra menulis desain, implementasi dan pengujian utama. Subagent Architect memetakan kode dan model lain memeriksa desain. Subagent Developer memeriksa implementasi pada 3264a99 dan perbaikan pada 91863af. Rute yang diminta adalah Astra 6.3 xhigh untuk Architect, Sol 6.2 high untuk pemeriksaan desain, Astra 6.3 high untuk Developer, Sol 6.2 high lalu xhigh untuk debugger. ID efektif tidak terkonfirmasi dari host. Debugger juga menulis perbaikan terbatas. Peninjau berikutnya perlu independen dari keluarga Astra dan Sol.

## Bukti dan batas

| Kriteria | Perintah dan pengamatan lokal | Hasil |
|---|---|---|
| AC-1 | `python3 -Bu tests/macos/site.py` membuka jendela Blood UI dan panel Site Manager. Dua akun tampil pada domain yang sama, 12 entri di pemilih. Worker mengunduh 5.376.000 byte yang cocok dengan masukan. Server memeriksa tantangan PKCE sintetis. | 0 |
| AC-2 | Uji yang sama memeriksa satu login untuk sepuluh file sesudah restart, akun yang salah, putus aktif dan pencabutan hanya untuk A. Perintah simpan umum ditolak. Rahasia sintetis tidak ditemukan di berkas SQLite dan pratinjau. | 0 |
| AC-4 | Uji yang sama menahan 200, revisi berbeda dan hash salah. Saat metadata memberi 403, 429 atau 503, bagian 1.048.576 byte tetap ada tanpa permintaan isi. Setelah pulih, permintaan berlanjut dari batas itu. | 0 |
| BUG-003 dan BUG-004 | Developer kedua menjalankan `python3 -Bu tests/macos/site.py` pada 91863af. Gangguan layanan dan izin dibedakan. Penolakan invalid_grant menghapus akses A saja. Login ulang memulihkan A. | 0 |
| AC-3, AC-4 | `python3 -Bu tests/macos/site.py --100gb` pada 91863af memulai ulang worker dengan parsial sparse sintetis 78.000.000.000 byte dan bukti segmen yang disiapkan oleh fixture. Revisi berubah menghasilkan nol permintaan isi. Revisi sama mengambil tepat 22.000.000.000 byte dalam 20.981 rentang tanpa celah atau pengulangan. Worker memeriksa seluruh isi lalu menerbitkan 100.000.000.000 byte. | 0 |
| Integrasi | `python3 -Bu tools/check.py` dan `python3 -Bu tests/macos/workspace.py` pada 91863af. Empat target, dua salinan bersih dan kegagalan terencana untuk isolasi paket. | 0 |
| Regresi | `python3 -Bu tests/macos/worker.py`, `python3 -Bu tests/macos/download.py` dan `python3 -Bu tests/macos/segments.py` pada 91863af. Migrasi sampai versi 4, UI, pemulihan, TLS dan rentang hingga 4.294.967.313 byte. | 0 |

Hash Dropbox untuk 100 GB berisi nol, dihitung terpisah di Python dan diverifikasi saat pembacaan ulang oleh worker, ialah `9ed4c1d99258631e08d21d16338b5c1f6fc68ce88b5cf580fcc949805988eaa8`. Percobaan ini tidak mengunduh 78 GB pertama. Uji putus aktif dengan data nonnol memakai bagian pertama 1 MiB yang benar benar diterima worker. Pemeriksaan ulang bagian besar saat lanjut dapat menahan respons IPC selama pembacaan lokal.

## Rencana kualifikasi dari arsip

1. Siapkan Mac dengan pengguna OS dan browser uji terisolasi, aplikasi Dropbox native yang disetujui untuk uji, callback `http://127.0.0.1:53682/callback`, kunci publik `BDSM_DROPBOX_APP_KEY`, dua akun uji dan objek sintetis 100 GB. Gunakan izin baca pada [spesifikasi](../../specs/bdsm/0005-site-dropbox.md). Profil BDSM_TEST_ROOT selalu mematikan akses eksternal dan Keychain asli.
2. Pada Site Manager, hubungkan A dan B melalui browser sistem. Pilih satu dan banyak file, periksa halaman lanjutan, identitas akun, persistensi Keychain dan pemulihan setelah restart. Pastikan satu autentikasi untuk sepuluh pekerjaan dengan keputusan per file (AC-1, AC-2).
3. Setelah 78 GB resmi persisten, hentikan proses dan kedaluwarsakan akses. Periksa ulang akun dan metadata. Ukur seluruh rentang, byte termasuk probe, hash resmi serta hasil akhir. Ulangi dengan revisi berbeda, pastikan nol permintaan isi dan parsial tetap ada (AC-3, AC-4).
4. Putus saat aktif, uji callback terlambat, cabut izin resmi, periksa profil, Keychain, log dan ekspor privat. Coba akun salah lalu akun yang sesuai (AC-2). Jangan simpan data rahasia di laporan.
5. Kualifikasi layanan tetap wajib sebelum aktivasi. AT04 lengkap menunggu 028, AT06 lengkap menunggu 019. Periksa ulang cabang dan SHA remote sebelum publikasi. Bila perlu kembali ke skema lama, hentikan worker, simpan profil serta registri baru dan pulihkan cadangan konsisten sesuai spesifikasi.

## Riwayat lokal

| Commit | Perubahan | Bukti |
|---|---|---|
| ff1d740 | Desain 0004, detail dan indeks | Inspeksi Architect dan pemeriksaan silang |
| 44cbd8d | Skema 4 dan migrasi | Worker, cadangan dan pemulihan |
| 9146582 | Worker, akses dan segmen | Uji loopback |
| 73686ae | Uji multiakun | [Antrean server](bugs/BUG-001.md) |
| a85f15f | Panel Site Manager | Jendela dan pemilih native |
| 8445e27 | Generasi sesi dan hasil verifikasi | Uji 401 |
| 3264a99 | Uji panel dan pemulihan ukuran penuh | [Pemilik token](bugs/BUG-002.md) |
| 64e27e8 | Alasan penolakan metadata | [Status layanan](bugs/BUG-003.md) |
| 91863af | Hapus akses setelah penolakan izin | [Status akun](bugs/BUG-004.md) |
