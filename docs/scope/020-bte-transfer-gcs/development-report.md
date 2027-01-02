# 020 · Integrasi lokal pada f5655c2

[Riwayat dan pemetaan](resume-report.md). Pengembang Astra high memeriksa 11 blob kode dan uji baru terhadap 743607d. Semuanya identik. main.blood hanya menambahkan tiga baris untuk gcs sesudah source. Spesifikasi [0010](../../specs/bte/0010-transfer-gcs.md) dan scope cocok dengan arsip setelah penyesuaian nomor. Tidak ada perubahan pada manifest, paket produk atau kontrak 023 dan 038.

* python3 tools/check.py keluar 0 untuk empat target dan 47/47 tes inti. blood check probe serta blood lint keluar 0 tanpa temuan.
* Leader menjalankan python3 tests/macos/gcs.py --large pada server privat. Kelima AC lokal lulus, termasuk BUG-001, BUG-002 dan restart dari 4.294.967.296 byte dengan sisa sembilan byte.
* Pengulangan unduh HTTP kosong dan 4.294.967.297 byte menggunakan fixture streaming sementara menghasilkan SHA256 dan CRC32C yang sama dengan bukti arsip di bawah.
* source.py, source_network.py, control.py, reservations.py, journal.py dan verify_dependencies.py lulus. Keputusan 023 pulih dari 9/13 bagian pada 100 MiB dengan satu unggahan SFTP dan satu versi S3. Matriks 038 lulus 7/7 dengan Azurite lokal.

Semua masukan sintetis. Bukti layanan GCS resmi tetap terbuka. Prosedur kualifikasi di bawah masih berlaku. [Hasil uji integrasi akhir](test-report.md) menggantikan hitungan tes lama.

---

## Arsip 020 · Pengembangan dan verifikasi lokal

Pada main, rancangan ba6ee21 dan implementasi 9673575 memakai basis 0dc2b69. Subagen pengembang Astra high menulis adapter dan uji dalam tugas terkoordinasi. Leader mengambil alih pengujian loopback saat dua sesi tertahan pada izin host. Debugger Sol high memperbaiki [BUG-001](bugs/BUG-001.md). Pengembang verifikasi Astra high memeriksa diff lengkap, blood check probe dan blood lint tanpa temuan. Model dan effort diperiksa dari metadata host.

## Pemeriksaan langsung

Semua perintah berikut keluar 0 pada masukan implementasi 9673575 di macOS 27.3.1 arm64, Python 3.9.6 dan Blood 0.0.23. Data sintetis privat.

* python3 tests/macos/gcs.py --large menguji AC-1 sampai AC-5 melalui HTTP, Swift, C dan probe Blood. Daftar berhalaman membedakan dua ejaan Unicode dan mempertahankan token. Pembacaan bersyarat memeriksa CRC32C dan publikasi eksklusif. Dua kondisi PATCH dan tiga balapan unggah mencegah timpa pada fixture.
* Server mempertahankan 1.789 byte saat balasan putus. Proses berikutnya mengirim dari sana. Pada 4.294.967.305 byte, SIGKILL sebelum blok terakhir dilanjutkan dari 4.294.967.296. Bukti salah, izin kedaluwarsa, revisi berubah dan sesi hilang menahan efek. Pemulihan akhir dua kali hanya menghasilkan satu versi. Proses kedua dapat menjeda dan membatalkan. URI hanya berada dalam berkas sesi privat, mode 0600.
* Uji tambahan Leader memakai turunan Handler sementara untuk mengalirkan objek kosong dan 4.294.967.297 byte, nol diikuti 123456789 untuk berkas besar. Panjang, CRC32C OIdZWg== dan SHA256 486644596dbdf9bcea906fd757051479fb9daafd899853199e536b60d7003f7a cocok pada berkas besar. Setelah memperbaiki panjang ekor pada fixture kosong, hash kosong juga cocok.
* python3 tools/check.py lulus untuk empat target dengan 41 tes inti. python3 -B tests/macos/verify_dependencies.py meluluskan tiga kasus. BLOOD_NO_VERDICT_CACHE=1 python3 -B tests/macos/verify.py menjalankan 47 tes, 83 referensi probe, restart nilai 101 dan 202, jurnal 72/100 dan AX complete di kedua aplikasi.
* BTE_LARGE=1 python3 -B tests/macos/local_copy.py membandingkan 4.294.967.299 byte, RSS 12.271.616. Statistik time memerlukan akses di luar sandbox. Satu pengulangan bersamaan kehabisan waktu 30 detik. Ulang berurutan tanpa perubahan batas lulus. python3 -B tests/macos/control.py lulus termasuk veto, jadwal, dua penulis dan restart.
* S3_LARGE=1 MINIO_BIN="$PWD/.blood/020/minio" python3 -B tests/macos/s3.py memakai biner MinIO Homebrew 2025-10-15T17-29-55Z yang diverifikasi SHA256 arsipnya. Uji lokal mencakup 513 bagian unik, SHA256, konflik dan kehilangan balasan. Tidak ada panggilan ke AWS, R2 atau GCS.

## Kualifikasi akhir yang belum dijalankan

Ikuti [prasyarat dan langkah per AC](../020-bte-transfer-gcs.md#pengembangan-lokal-dan-kualifikasi-akhir). Setelah ada persetujuan layanan dan biaya, bangun dengan python3 tests/macos/gcs.py --qualification-build DIR_BARU. Jalankan biner qualify dari direktori kerja privat 0700 per operasi. Sediakan berkas JSON profile dengan account, revision, origin https://storage.googleapis.com, bucket dan prefix khusus. grant memuat profile yang identik, checked dan expires dalam detik Unix dengan masa berlaku maksimum sejam, serta boolean list, read, write, resume dan patch sesuai izin. Pasok token sementara dari autentikasi resmi operator ke stdin, satu baris. Host bertanggung jawab mengikat identitas token dan izin pada akun yang sama. Jangan menulis token ke disk atau argumen.

Gunakan read KEY untuk daftar dan unduh ke copy, patch KEY GEN META untuk label sintetis dan upload KEY dari source. Ulangi upload pada direktori sama setelah gangguan. pause, resume dan cancel menerima KEY di direktori operasi itu. Hitung generasi aktual memakai inventaris versi terpisah. Build kualifikasi tidak menyediakan injeksi STOP. Gunakan penghentian proses terkontrol. Balapan tepat saat publikasi dan pencabutan akses layanan tetap harus dibuktikan. Tidak ada klaim produksi.
