# 023 · Serah terima pengembangan lokal

**Gate lokal lulus. Kualifikasi eksternal terbuka. Status 0/2.** Scope hilir dapat memakai keputusan Blood dan referensi macOS untuk pengembangan privat. Tidak ada aktivasi penghapusan di BDSM atau BTFS. Tidak ada push, PR atau rilis. Antrean publikasi berada pada sesi pengawas.

## Sumber yang diperiksa

Basis lokal main 0dc2b69c1731bb9423b8895b0c9c5325c756f152. Sidik workflow untuk pengembangan setelah perbaikan, review dan tes adalah 7b5f05443c48608a618d2759e58b085849e24ebd8ef82990d8f969d5590cd078. Pemeriksaan akhir mencakup seluruh selisih dari basis. Sesudah bde70b6 hanya laporan berubah.

| Commit pada main | Tugas dan berkas | Bukti |
|---|---|---|
| 8bb8de5 | design, spesifikasi 0008, scope dan indeks | [Rancangan](../../specs/bte/0008-keputusan-sumber.md) dan lima AC |
| 13e5942 | source, inti packages/bte, apps/probe, shared/macos dan tests/macos | [Pengembangan](development-report.md) dan [BUG-001](bugs/BUG-001.md) |
| bde70b6 | source, SourceCleanup.swift dan regresi pemulihan serta bukti terkini | [BUG-002](bugs/BUG-002.md) |
| fc9d4ba | source, review-report.md | [Persetujuan independen](review-report.md#review-ulang-main-2027-01-02) atas 17 berkas |
| 2778b8b | source, test-report.md | [Pengujian nyata per AC](test-report.md) |

Leader Astra menulis rancangan dan implementasi utama. Metadata Codex mengonfirmasi Architect Astra xhigh, Developer Astra high untuk verifikasi, Debugger Sol high untuk tiap temuan, Reviewer Terra high untuk kedua putaran dan Tester Sol medium. Setiap peran memakai subagen baru. Dua temuan ditutup masing masing dalam satu percobaan perbaikan. Graphify memperbarui ekstraksi dokumen dan AST sebelum setiap commit. Sebanyak 31 berkas tidak menghasilkan simbol AST. Hook pre-commit dan pencocokan tree mendampingi pemeriksaan diff Git.

## Batas operasional

AC1, AC3 dan AC5 lulus lokal. AC2 mencapai 1/2 pada 72 MiB dari 100 MiB dan melanjutkan hanya S3. AC4 menahan penghapusan tanpa bukti terkini. [Kualifikasi akhir](../023-bte-keputusan-sumber.md#kualifikasi) tetap memerlukan AWS berversi dan SFTP terkendali untuk AC2, lalu NAS atau disk fisik serta pencabutan hak versi AWS untuk AC4. Gunakan data sintetis dan izin khusus setelah disetujui. Jangan menyimpulkan kelulusan penyedia dari MinIO atau perangkat fisik dari citra APFS. Uji dua paket berada di 035.

Host harus mengendalikan penulis eksternal, membekukan seluruh komitmen, menyediakan bukti yang terikat ke operasi, dan memagari pemulihan cadangan. Bila registri dan jurnal sama sama dipulihkan ke masa lalu, kecocokan internal saja tidak cukup. Tahan mutasi sampai kepemilikan dibuktikan kembali. Untuk mundur, hentikan pemanggil dan pertahankan jurnal serta hak selama rekonsiliasi. File yang sudah terhapus tidak dijanjikan dapat dipulihkan.
