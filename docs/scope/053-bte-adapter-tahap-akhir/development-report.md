# 053 · Pengembangan lokal · Arsip 4cd0a0c

Basis main dan origin/main lokal 0dc2b69. Spesifikasi [0012](../../specs/bte/0012-adapter-p2.md) dan [matriks per AC](../053-bte-adapter-tahap-akhir.md) pada 3ceae6b. Leader Astra menulis desain, kode dan tes. Scout Astra xhigh memetakan prasyarat 007, 012, 018. Developer Sol high memeriksa hasil secara terpisah. Identitas dan effort dicocokkan dengan metadata turn_context Codex.

## Kontrak yang dapat dipakai hilir

Kompilasi providers/p2 dengan BTE_LOCAL_QUALIFICATION, pasok profil loopback, grant per aksi, backend dan callback keputusan Blood seperti pada tests/macos/P2Probe.swift. Satu direktori privat per pekerjaan. Gunakan list untuk snapshot, read dengan SHA256 harapan dan publish untuk satu nama baru. Simpan journal bersama hasil, jangan buang saat held. Batal tetap melarang pembersihan. Tidak ada API penghapusan. Build biasa mengecualikan kelima berkas adapter. Tidak ada perubahan paket, host, skema produk, akun atau instalasi.

| AC | Pemeriksaan dan batas |
|---|---|
| AC1 | Hak daftar, baca, buat dan verifikasi terpisah. Persetujuan buat membutuhkan akar eksklusif. Profil mengikat layanan, akun, origin, akar dan revisi. Hanya token sintetis. Ketentuan penyedia dan persetujuan tenant tetap mengikuti matriks. |
| AC2 | Tracer Swift membaca 65.792 byte, hasil Blood verified dan perbandingan biner cocok. Snapshot baru sebelum dan sesudah baca. Maksimum 256 berkas biasa per daftar, 16 halaman Graph atau Box dan 256 KiB per muatan. Akar khusus dengan nama ASCII sederhana. Daftar ambigu atau tak lengkap tertahan. |
| AC3 | Satu PUT Swift bersyarat, sesi Graph satu rentang dengan fail, multipart/form-data Box, uploadNew pada port MEGA. Tulis 1 sampai 262.144 byte. Periksa bukti penuh melalui SHA256 CryptoKit dan integrity Blood. Perubahan satu byte menghasilkan isolated. |
| AC4 | Kunci penulis, niat sinkron sebelum efek, tanda terima dan bukti persisten. upload_step Blood mengizinkan adopsi dengan revisi cocok. Setelah respons hilang, Swift memerlukan metadata operasi pada akar eksklusif. Tiga lainnya tetap held tanpa tanda terima. Tidak ada retry buta. |

## Regresi

python3 tools/check.py meluluskan bte, bdsm, btfs dan workspace termasuk 38 tes inti. python3 -B tests/macos/control.py keluar 0 dengan sepuluh kelompok PASS. python3 -B tests/macos/local_copy.py terhenti karena sandbox menolak sysctl kern.clockrate dari time -l. Pengulangan berizin keluar 0, perbandingan 134.217.728 byte cocok, RSS puncak 11.812.864 byte dan empat batas restart sesuai harapan. Tidak ada varian BTE_LARGE. Probe dan server sintetis berjalan di direktori sementara privat pada port dinamis. Hasil pengujian ulang dicatat dalam [laporan uji](test-report.md).

## Batas kualifikasi

MEGA memakai port sesi node dengan fixture callback, tanpa menautkan SDK eksternal. Tiga jalur REST dibatasi ke loopback, termasuk URL pengalihan dan unggah. Integrasi tenant, persetujuan distribusi dan perilaku layanan sebenarnya tetap memerlukan konektor yang diaudit dan sandbox masing masing. Seluruh AC eksternal di [scope](../053-bte-adapter-tahap-akhir.md#gerbang-per-ac-untuk-masing-masing-layanan) tetap terbuka.

## Perbaikan AC4

Verifikasi Developer menemukan [BUG-001](bugs/BUG-001.md) saat POST SharePoint berlangsung. Debugger Sol high mereproduksi dan memperbaiki pemeriksaan sebelum PUT. Pengujian baru menuntut nol pengiriman isi setelah pembatalan. Regresi tambahan python3 -B tests/macos/journal.py dan python3 -B tests/macos/reservations.py keluar 0, termasuk pemulihan dari 72/100, persaingan penulis serta konflik nama.

## Putaran kedua pengembangan

[Review awal](review-report.md) memicu dua koreksi atas d53ec02. Pada BUG-002, HTTP.swift kini memeriksa metadata HEAD terhadap ETag dan ukuran setiap entri sebelum mengekspos daftar. Header manifest dinamis atau statis menahan seluruh snapshot. Biayanya satu permintaan metadata per entri per pemindaian. Pada BUG-003, hanya daftar Swift boleh mengubah respons 204 tanpa isi menjadi daftar kosong. Badan kosong pada 200 tetap gagal. Fixture tests/macos/p2.py mencakup slo, dlo, stale-head, empty-body serta daftar dan publikasi pertama pada container kosong. Developer Sol high kedua memeriksa selisih dan mengompilasi semua adapter serta probe dengan warnings-as-errors.

## Integrasi pada bd08f7a

[Handoff](resume-report.md) dan desain 5eb8879 mempertahankan kontrak arsip. Developer Sol high memeriksa bahwa seluruh providers/p2 dan dua berkas uji P2 cocok byte demi byte dengan 4cd0a0c. Cabang executor, source dan gcs pada probe gabungan tidak mengubah protokol integrity dan multipart. Tidak ada perubahan pada inti, produk atau dependensi.

BLOOD_OFFLINE=1 python3 tools/check.py keluar 0 pada empat target dengan 49/49 tes BTE. python3 -B tests/macos/verify_dependencies.py lulus 3/3. Leader menjalankan python3 -Bu tests/macos/p2.py tanpa cache verdict pada sumber gabungan. Keempat layanan mencetak AC1..AC4 local OK dan proses keluar 0. Batas fixture tetap berlaku.

Regresi python3 -Bu pada tests/macos meluluskan journal.py, reservations.py, local_copy.py, executor.py, control.py serta gcs.py. MinIO lokal privat pada port dinamis meluluskan s3.py termasuk balasan hilang, konflik dan satu versi setelah restart. Variasi file besar tidak dijalankan paralel.
