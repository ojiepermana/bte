# 001 · Kelayakan macOS

Dua fitur lulus pada Mac arm64 yang diuji. [Spesifikasi](../../specs/_root/0001-kelayakan-macos/index.md) · [Verifikasi pengembangan](development-report.md) · [Review](../../reviews/2026-12-28-main.md) · [Pengujian akhir](test-report.md) · [Cara mengulang dan batas native](../../../tests/macos/README.md)

## Keputusan dan hasil

* AC-1 dan AC-2. Dua target Blood UI menghasilkan jendela sendiri. Restart membaca perubahan eksternal pada SQLite. Penanda pecahan serta berkas rusak ditolak tanpa menimpa data.
* AC-3. Konsumen memakai paket BTE tanpa UI dan berjalan sebelum kedua desktop.
* AC-4. File sementara dibaca pada offset 4294967313. Tidak ada callback yang disimpan. Pembatalan setelah potongan pertama dan kegagalan tulis menghasilkan jumlah panggilan berbeda dari penyelesaian normal.
* AC-5. Belum ada jaringan atau pemilihan backend. Lisensi, pemeriksaan host, batas masa pinjam dan risiko distribusi tercatat. TLS serta kriptografi bawaan Blood dilarang pada jalur produksi.

## Riwayat verifikasi

Astra (gpt-6.3-astra) memimpin dan menulis spesifikasi, implementasi dan tes di sesi utama. Subagent arsitek Astra xhigh memeriksa rancangan. Developer Sol high memverifikasi hasil. Reviewer Sol high meminta perubahan pada 86943f2. Debugger Sol high membuktikan penyebab [BUG-001](bugs/BUG-001.md) dalam satu percobaan. Astra memperbaiki kode dan tiga pemeriksaan. Reviewer baru menyetujui perbaikan dan integrasi ulang. Tester Sol medium menjalankan suite akhir. Semua Sol memakai gpt-6.2-sol. Model dan tingkat penalaran diperiksa lewat turn_context Codex.

Revisi sumber workflow saat gate pengembangan, review dan tes adalah `06d3a716f23250c7a67f63aeaea9bcd91dc3fea376400976a63068742f217e8d`. Kode di 830b089, review e73bbc0 dan pengujian 3c72d38 identik untuk semua masukan build dan suite. Penutupan mengubah dokumentasi saja. Centang yang sudah terbukti dipertahankan saat penyelarasan status.

Di luar sesi ini, f74bcd5 memasukkan dua PNG dari 6aa6623 dan 3f5d036 menambahkan README. Remote sudah mencapai 3f5d036 sebelum pengujian akhir. Riwayat dipertahankan. Publikasi sisa scope melalui push biasa ke main tanpa PR. SHA penutupan dapat dilihat melalui `git log -1 --format=%H -- docs/scope/001-root-kelayakan-macos/final-report.md`.

Bukti terbatas pada satu lingkungan pengembangan. B01 sampai B05, paket rilis, pemutusan I/O yang sedang memblokir dan validasi jaringan belum diuji. Untuk membatalkan percobaan, hentikan proses dan buang direktori sementara khusus uji. Tidak ada migrasi data produk. Standar workspace tetap milik 002.

## Commit scope pada main

Tugas design mencakup desain. Tugas probe mencakup pengembangan, perbaikan, review dan uji. Bukti per tahap tertaut di atas.

| SHA | Perubahan | Tahap | Berkas |
|---|---|---|---|
| `c95bb631d2c9a9a469a2bfcfdb6c0e657491c75d` | docs(root): tetapkan bukti kelayakan Blood pada Mac | architect | `docs/scope/001-root-kelayakan-macos.md`, `docs/specs/_root/0001-kelayakan-macos/index.md`, `docs/specs/_root/0001-kelayakan-macos/rationale.md` |
| `1b702bec3f0886eb1f70328934a676584a9be76b` | feat(root): bangun dua desktop Blood dan konsumen FFI tanpa UI | develop | `.gitignore`, `apps/bdsm/main.blood`, `apps/bdsm/package.blood`, `apps/btfs/main.blood`, `apps/btfs/package.blood`, `apps/probe/main.blood`, `apps/probe/package.blood`, `apps/probe/read.c`, `package.lock`, `packages/bte/package.blood`, `packages/bte/probe.blood`, `shared/desktop/note.c`, `shared/desktop/package.blood`, `shared/desktop/window.blood`, `workspace.blood` |
| `94c8a8bcdf014a4b1dbaf490f3bf86424f26467b` | test(root): uji jendela, restart SQLite dan pembatalan di Mac | develop | `packages/bte/probe_tests.blood`, `test-preferences.json`, `tests/macos/README.md`, `tests/macos/verify.py`, `tests/macos/window.swift` |
| `86943f2fd68df819f6c33ed39cf1e78f699e9dee` | docs(root): catat hasil verifikasi dua host dan FFI | develop | `docs/scope/001-root-kelayakan-macos.md`, `docs/scope/001-root-kelayakan-macos/development-report.md` |
| `c5f0b42edd3c74164d05b5a8673902c9b808b841` | docs(review): catat kekurangan uji kegagalan native | review | `docs/reviews/2026-12-28-main.md` |
| `830b0890deeb710c7e57db7dc97a4e0ab3a09e34` | fix(root): tolak penanda tidak valid dan uji kegagalan native | develop | `docs/scope/001-root-kelayakan-macos/bugs/BUG-001.md`, `shared/desktop/note.c`, `tests/macos/verify.py` |
| `49998cc38346db6f0dc42649a217cffe1f4d76f6` | docs(review): konfirmasi tiga perbaikan pada 830b089 | review | `docs/reviews/2026-12-28-main.md` |
| `3ad1d33aeeee9bcf94f8358658553d1452310a00` | docs(root): verifikasi integrasi setelah pembaruan main | develop | `docs/scope/001-root-kelayakan-macos/development-report.md` |
| `101c48b6642bc9aa1a2d1965e13242d61af54053` | docs(review): periksa integrasi setelah pembaruan PNG | review | `docs/reviews/2026-12-28-main.md` |
| `e73bbc006fb37f2b260a3605a7283751c861e5a8` | docs(root): cocokkan ulang masukan build dan hasil restart | develop | `docs/scope/001-root-kelayakan-macos/development-report.md` |
| `3c72d383e63df1fc8076f8bb41cdba54609b8a9b` | docs(review): setujui integrasi akhir scope 001 | review | `docs/reviews/2026-12-28-main.md`, `docs/scope/001-root-kelayakan-macos.md` |
| `6db973707337da95bae21338c47643c5c3ef995d` | docs(test): catat kelulusan lima kriteria pada Mac arm64 | test | `docs/scope/001-root-kelayakan-macos.md`, `docs/scope/001-root-kelayakan-macos/test-report.md` |
