# 017 · Inventaris dan operasi file lokal BTFS

Dua fitur selesai untuk BTFS-005. Progres P0 macOS menjadi 35/81. Tidak ada keputusan rilis produk.

* [Spesifikasi 0004](../../specs/btfs/0004-inventaris.md) dan [bukti pengembangan](development-report.md) mencakup AC-1 sampai AC-4. Panel membedakan hasil parsial, menjaga pilihan dan meminta tinjauan baru sebelum mutasi.
* [Review independen](review-report.md) berakhir dengan Approve pada 9126b9a setelah dua putaran perbaikan. Pemeriksaan pohon dalam, folder tertutup dan perubahan di awal serta akhir daftar lulus.
* [Uji akhir](test-report.md) pada 25eb03a meluluskan enam perintah scope. Uji tambahan 001 verify.py masih gagal pada ekspektasi lama 45 referensi probe. Baseline dan revisi ini sama sama menghasilkan 75. Skrip asli tidak berubah.

## Batas dan pemulihan

Hanya profil lokal terkelola dengan pohon stabil untuk mutasi. Satu file biasa atau folder kosong per tindakan, tanpa timpa. Hapus permanen tidak dapat dibatalkan oleh aplikasi. Batas 9.999 entri dan pemeriksaan akhir 1,5 detik menghasilkan status parsial bila terlampaui. Checksum interaktif sampai 64 MiB. Tidak ada snapshot atomik terhadap proses di luar koordinasi. Jika hasil meragukan, muat ulang sebelum bertindak. Hentikan worker dan pulihkan paket sebelumnya untuk mundur. Tidak ada migrasi. Jaga database serta reservasi. Bukti layanan 022, banyak tujuan 029 dan isolasi lintas paket 035 tetap terpisah.

## Pelaksanaan

Leader Astra 6.3 medium menulis spesifikasi, kode dan pengujian di sesi utama. Semua pekerja berupa subagent. Scout Astra xhigh membaca kode. Empat validasi Developer Astra high dan tujuh investigasi Sol high mendukung perbaikan BUG-001 sampai BUG-007. Tiga reviewer Sol high independen meninjau seluruh perubahan. Tester Sol medium menjalankan pengujian akhir. Identitas dan effort sesuai turn_context Codex.

Sidik gate sebelum sinkronisasi status adalah `cbb693f4aa72b8b0be683364f73a206f62a3e3c1fdd3ce335d9ebfea377d77ae`. Sesudahnya hanya laporan, indeks, status dan changelog berubah. Bukti tetap merujuk revisi yang diperiksa. Repositori bte, main, awal 8c5bb5adfb5ad8ff05c07016f6a3601784dd7717. Publikasi langsung ke origin/main tanpa PR, merge atau force push. SHA penutup dapat diperiksa dengan `git log -1 --format=%H -- docs/scope/017-btfs-inventaris-dan-operasi-file/final-report.md`.

## Riwayat commit

| SHA | Tahap dan tugas | Subjek | Berkas |
|---|---|---|---|
| 1806095925b71f9d2a40f2da82cad303ccbdbf05 | architect design | docs(btfs): tetapkan inventaris lokal dan batas mutasi eksplisit | 017-btfs-inventaris-dan-operasi-file.md, 0004-inventaris.md |
| d15151ddd4692ef4ee88e1ae27cf3a3afaef4bb5 | develop files | feat(btfs): tinjau inventaris berhalaman dan mutasi lokal eksklusif | copy.m, inventory.m, inventory_ui.inc, package.blood, panels.h, panels.m, rights.m |
| 1a04d0696dfe70df48aaedb5f50f6498d43d5e8c | develop files | test(btfs): periksa pilihan parsial, revisi dan reservasi setelah interupsi | BUG-001.md, BUG-002.md, BUG-003.md, BUG-004.md, inventory.py, panels_ui.m |
| f4c1deb3fbb2dabdc2f25cf5727c7d8fde919919 | develop files | docs(btfs): rekam validasi inventaris dan operasi lokal | 017-btfs-inventaris-dan-operasi-file.md, development-report.md, 0004-inventaris.md |
| 9eff9475df8a8728b015a09801eb5cd39940866d | review files | docs(review): catat waktu verifikasi dan duplikasi folder | review-report.md |
| 54050c9bec74e39029f96360c319b45b36618e12 | develop files | fix(btfs): batasi pemeriksaan revisi per halaman | inventory.m, inventory_ui.inc, BUG-005.md, inventory.py |
| 9070a4e01d74e689423f76dbc0d69583a46cc237 | develop files | fix(btfs): tampilkan satu baris per folder beserta pengecualian | inventory.m, BUG-006.md, inventory.py |
| 3679b00300210d4fe1ac79e163ded981a21bae7d | develop files | docs(btfs): rekam hasil uji pohon dalam dan folder tertutup | development-report.md |
| 182ee2f3d8d4797352296ff1cef806634f16e29d | review files | docs(review): catat perubahan pada halaman yang sudah diperiksa | review-report.md |
| 761edcb3d277bfb6540392765c7e134c3672fb68 | develop files | fix(btfs): periksa kembali halaman awal sebelum menyatakan lengkap | inventory.m, BUG-007.md, inventory.py |
| 9126b9ac310664cd79d1e5be0860d95bf5328045 | develop files | test(btfs): periksa baris terakhir pada transisi verifikasi | development-report.md, inventory.py |
| 25eb03a96561df8f6220250fd19f40bbfc7ccd40 | review files | docs(review): terima perbaikan setelah verifikasi ulang inventaris | review-report.md |
| f9b2dbb694bf9bd6c4196e026ca1383caaf112db | test files | docs(test): catat uji AppKit, worker dan dua klon untuk 017 | test-report.md |
