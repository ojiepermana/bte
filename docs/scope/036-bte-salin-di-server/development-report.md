# 036 · Pengembangan pada main 4fede55

Leader Astra memasukkan hanya perubahan 036. Developer Sol high membandingkan 17 berkas kode dan uji dengan arsip e189be0. Sebanyak 15 berkas identik. Probe tetap melayani executor, stage serta source. GCS mempertahankan kepemilikan deskriptor pinjaman pada staging 025. Build staging menyertakan PrivateStore.swift setelah pemindahan UploadStore.

Leader menjalankan python3 tools/check.py dan MINIO_BIN="$PWD/.blood/053/minio" python3 -Bu tests/macos/server_copy.py. Keduanya keluar 0. Empat target, 55 tes inti, semua kasus salin sintetis dan penahanan kombinasi MinIO lulus. Developer menjalankan python3 -Bu tests/macos/executor.py dan python3 -Bu tests/macos/staging.py. Keduanya keluar 0 setelah pengulangan staging secara berurutan. Percobaan pertama staging gagal saat build Blood bersamaan. AC5 tetap terbuka.

---

## Arsip pengembangan

# 036 · Pengembangan lokal

Leader Astra menulis implementasi berdasarkan [0014](../../specs/bte/0014-salin-server.md). Architect Astra memetakan prasyarat 018 dan 020. Developer Sol memeriksa implementasi dan menemukan [BUG-036](bugs/BUG-001.md). Debugger Sol memperbaiki peminjaman grant. Semua pekerja berupa subagent baru.

Jalankan dari root dengan Blood 0.0.23, Swift, Clang dan MinIO RELEASE.2025-10-15T17-29-55Z di lokasi privat.

```sh
python3 tools/check.py
MINIO_BIN="$PWD/.blood/036/minio" python3 -B tests/macos/server_copy.py
```

Keduanya keluar 0. Empat target dan 49 tes inti lulus. Probe GCS melanjutkan dari token setelah SIGKILL dengan dua POST dan nol akses media. Setelah respons akhir hilang, metadata membuktikan hasil pada dua restart. Izin, perubahan profil, revisi, CRC, token berulang, balapan dan veto diuji.

Probe S3 memakai versi eksplisit, satu bagian, CRC32C penuh dan tujuan kosong. Fixture HTTP sintetis menguji finalisasi normal, 412, XML Error dalam 200, SIGKILL dan pencabutan izin. Relay membatasi GET pada daftar versi dan memeriksa badan PUT kosong. MinIO lokal menolak bagian dengan HTTP 400 karena checksum tidak tersedia pada UploadPartCopy. Adapter menahan sesi tanpa finalisasi. MinIO belum kompatibel untuk kombinasi ini.

Jurnal privat menyimpan niat dan sesi. Bila respons hilang tanpa bukti tujuan, hentikan efek dan pertahankan jurnal untuk pemeriksaan operator. Sesi multipart yang belum selesai dapat membutuhkan pembersihan oleh pemilik bucket. Gunakan hanya fixture sekali pakai. AC5 tetap terbuka. Tidak ada aktivasi produk, baca balik atau fallback lokal.
