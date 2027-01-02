# 023 · Bukti uji lokal

Revisi fc9d4ba, kode bde70b6. Diff dari 0dc2b69 pada main mencakup 17 berkas. Pemeriksaan Git bersih. Lingkungan macOS arm64, Blood 0.0.23, Swift, Clang dan SQLite sistem. Jalankan dari root dengan umask 077. Untuk jaringan, gunakan Python 3.12 dari [prefix privat 015](../../../tests/macos/servers/README.md), WsgiDAV dan Cheroot untuk WebDAV, serta MINIO_BIN menunjuk MinIO RELEASE.2025-10-15T17-29-55Z. Gunakan data sintetis dan loopback. Semua nama skrip di bawah relatif ke tests/macos dan dijalankan dengan `python3 -Bu`.

## Bukti per AC

| AC | Pengamatan lokal | Kualifikasi akhir |
|---|---|---|
| AC1 | Uji Blood dan source.py. Daftar menyusut, indeks ganda, sesi salah, status tidak terbukti dan veto menahan. Pelepasan Salin eksplisit baru membuka jalan ke retensi. Kontrol hilang menolak Pindahkan | Aturan lokal diuji sepenuhnya |
| AC2 | source_network.py. SFTP selesai, SIGKILL sesudah sembilan bagian 8 MiB dari 100 MiB. Keputusan 1/2 sebelum lanjut. Hanya S3 melanjutkan, 13 nomor unik, satu finalisasi dan satu versi. Jeda dan batal saat respons hilang tetap menahan walaupun hasil menjadi 2/2 | Ulangi putus dan kehilangan respons dengan bucket AWS sintetis berversi, izin multipart serta baca dan SFTP terkendali. Audit nomor bagian, versi dan jumlah kirim. Belum diuji di AWS |
| AC3 | Blood dan source.py. Maksimum dari waktu bukti terakhir per rencana ditambah 1 jam, 24 jam, 7 hari atau durasi khusus. Luapan dan nol ditahan. Batal bersamaan dengan tenggat menghasilkan satu keadaan konsisten | Tidak memerlukan layanan |
| AC4 | source.py dan source_network.py. Pembaca, file pengganti, tujuan hilang atau berubah, izin dicabut dan hilangnya akses baca balik SFTP atau observasi versi S3 menahan penghapusan | Perlu NAS atau disk fisik privat. Lepas saat jatuh tempo dan pasang ulang dengan isi berubah. Pastikan sumber utuh. Pada AWS gunakan profil uji 018, cabut akses versi dan periksa veto. Semua ini belum diuji |
| AC5 | source.py. Dua proses menghasilkan satu niat dan satu hapus. Cadangan usang ditolak. SIGKILL sebelum efek masih bisa dibatalkan. Sesudah efek tanpa tanda terima hasil tetap ambigu. Retry tidak memanggil jalur transfer | Uji proses lokal selesai. Dua paket produk terpasang menjadi bagian 035 |

## Regresi

Semua baris berikut keluar 0 pada pengujian yang diterima. Tester Sol medium menjalankan empat baris pertama pada fc9d4ba. Leader menjalankan regresi tambahan dan memeriksa kembali keluaran. Perubahan setelah uji besar hanya menyentuh pemulihan penghapusan, probe 023, uji 023 dan laporan. Skrip serta dependensi uji besar tetap sama.

| Perintah | Hasil |
|---|---|
| `python3 tools/check.py` | 42/42 BTE, lint bersih, empat target lulus |
| source.py, source_network.py, journal.py, control.py | AC1 sampai AC5 di atas. Jurnal melanjutkan 72/100 hanya pada tujuan kedua. Kendali mencakup replay, jatuh tempo dan 72 jam luring simulasi |
| verify_dependencies.py dan verify.py | 3 uji graf, 48/48 tes workspace, 87 referensi probe, restart privat 101 dan 202, kedua host mencapai AX complete |
| workspace.py | Dua salinan HEAD, build bersih dan kegagalan sintaks yang disengaja dikenali |
| reservations.py, `BTE_LARGE=1 python3 -Bu tests/macos/local_copy.py` | Klaim pembaca dan balapan penulis, pemulihan, cmp 4.294.967.299 byte, checkpoint 16 MiB dan timer 4 MiB |
| volumes.py, volume_operator.py, volume_network.py | Citra APFS, penggantian volume, pelepasan dan penyambungan WebDAV privat dua kali. Identitas berubah ditahan |
| servers/loopback.py --protocol sftp, juga dengan --large | Lanjut dua arah, peer batal, uji diam 61 detik, host berubah dan 4.295.103.875 byte tiap arah |
| `S3_LARGE=1 python3 -Bu tests/macos/s3.py` | MinIO 4.294.967.297 byte, 513 bagian unik, satu finalisasi, SHA256 cocok. Respons terpotong, konflik dan perubahan isi diuji |

Percobaan awal gagal mengikat loopback dalam sandbox. Percobaan lain mengalami timeout saat menjalankan probe sumber, volume dan salinan lokal. Pengukuran RSS salinan besar di sandbox juga gagal. Pengulangan tanpa mengubah batas waktu atau asersi lulus dengan akses lokal yang disetujui. hdiutil memperingatkan deprekasi. Tidak ada perubahan izin aplikasi, akun pribadi, biaya layanan atau akses produksi.
