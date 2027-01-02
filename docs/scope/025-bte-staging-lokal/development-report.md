# 025 · Implementasi dan bukti runtime

Pada main setelah 7678d97, dev025 (Astra 6.3 high terkonfirmasi melalui metadata Codex) mengerjakan kode dan tes sebagai tugas terkoordinasi. Leader memeriksa perubahan, menjalankan ulang probe dan memegang commit. Tidak ada perubahan versi, dependensi, skema produk atau aktivasi provider.

* AC1 dan AC2. [Kebijakan](../../../packages/bte/staging.blood) dan [uji inti](../../../packages/bte/staging_tests.blood) memisahkan ruang puncak dan ruang tambahan. Jalankan python3 tools/check.py bte (51/51, keluar 0). Untuk TF08 hasilnya 20 GB puncak dan 200 GB lalu lintas dasar. Pada 15 GB bebas tidak ada klaim, file staging atau GET media. Ukuran tanpa batas tertahan. Tanggapan melebihi batas berhenti sebelum melampauinya. Klaim persisten atas file renggang menahan pesaing.
* AC3 sampai AC5. Jalankan python3 -Bu tests/macos/staging.py dari root (keluar 0). Probe membangun [koordinator](../../../shared/macos/Staging.swift) dan [pengikat GCS](../../../providers/gcs/staging/GCSStage.swift). Satu GET media bersyarat menghasilkan salinan privat. Setelah SIGKILL, offset mustahil ditolak lalu PUT melanjutkan di 8.388.608, tepat satu versi. Putus sebelum bukti baca tersimpan mengulang baca. Balasan akhir hilang pada tujuan kedua tidak mengulang tujuan pertama. File pengganti dan tautan bertahan. Pembersihan pulih setelah unlink.
* Regresi python3 tools/check.py workspace dan python3 tests/macos/gcs.py keluar 0. Semua fixture sintetis dalam direktori sementara privat dengan port dinamis.

## Kontrak host

Panggil stage_preview dengan ID sumber dan tujuan yang dipetakan tanpa tabrakan. Tujuan mengidentifikasi objek penuh. Masukkan penghuni yang masih tertahan sekali dan gunakan slot untuk grup baru. Bekukan satu StagePlan per grup yang boleh dibagi. Host menyediakan satu direktori privat stabil per volume, UUID volume tepercaya, margin tetap, pemilik unik dan direktori jurnal terpisah per penulis. Panggil provision sekali, run untuk mulai atau pulih, lalu cleanup setelah semua bukti tersimpan. Kunci eksklusif meliputi I/O sehingga pemanggil lain perlu mencoba lagi. Pembaca bertanggung jawab membatasi tulis dan memeriksa revisi. Penyedia bertanggung jawab atas jurnal protokol. Pertahankan semua jurnal sampai pembersihan berhasil.

## Integrasi pada 12e5d4d

Leader Astra memasukkan kode 4312ea9 dan 5bfd31b dari arsip 4f2a84e. Verifikator baru Astra 6.3 high memeriksa sembilan berkas identik dan satu penyesuaian pada apps/probe/main.blood yang mempertahankan executor 052 bersama stage. Adapter 053 tetap utuh. Penomoran 0013 mempertahankan seluruh kriteria. Ringkasan cocok dengan 62 baris indeks, termasuk 1/13 P2.

Pada sumber gabungan, python3 tools/check.py keluar 0 untuk empat target dengan 53/53 tes inti serta lint bersih. python3 -Bu tests/macos/staging.py keluar 0 untuk delapan kelompok pemeriksaan integrasi, termasuk pemulihan reservasi, unggahan dan bukti terminal. Leader menjalankan executor.py dan p2.py pada fixture privat dan memeriksa diff terhadap basis serta arsip.
