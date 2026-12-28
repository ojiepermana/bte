# 004 · Pencatatan pekerjaan

Ketiga fitur dan AC-1 sampai AC-4 [spesifikasi 0002](../../specs/bte/0002-jurnal-pekerjaan.md) selesai. Satu hasil tetap terverifikasi setelah restart dan hanya tujuan kedua dilanjutkan pada 72%. Tiga interupsi memulihkan 0, 0 dan 72 byte sesuai batas commit.

[Pengembangan](development-report.md) · [Review dan perbaikan](review-report.md) · [Penerimaan](test-report.md) · [Panduan API](../../../README.md#jurnal-pekerjaan-bte)

## Bukti dan penanggung jawab

Leader gpt-6.3-astra medium menulis spesifikasi, kode, tes dan dokumentasi di sesi utama. Subagent Architect Astra xhigh memeriksa rancangan. Peran lainnya memakai subagent gpt-6.2-sol. Model dan tingkat penalaran diperiksa dari turn_context Codex.

Developer high mereproduksi [BUG-001](bugs/BUG-001.md). Debugger high pertama dihentikan karena tidak memberikan laporan, lalu Debugger xhigh memvalidasi titik masuk main. Developer medium menguji perbaikannya.

Reviewer Sol high meminta dua perbaikan pada 7de371f. Developer medium mengonfirmasi temuan. Dua Debugger high membuktikan [BUG-002](bugs/BUG-002.md) dan [BUG-003](bugs/BUG-003.md) masing masing dalam satu percobaan. Developer medium memvalidasi 879a85c. Reviewer baru Sol high menyetujui 7acdd03. Tester Sol medium meluluskan 4990972 dengan 19 tes, dua klon bersih dan empat peluncuran desktop. Tidak ada temuan terbuka.

Gate pengembangan, review dan tes lulus pada revisi workflow `e05049b5e5a5780b2af74c369e88d63c27511659a80cb82b0941edf03d6f2dd8`. Saat penyelarasan status, checkpoint mengadopsi centang yang sudah dibuktikan. Hanya laporan, status, indeks dan changelog berubah setelah tes.

## Batas dan pemulihan

Host menjaga transaksi, keaslian bukti, referensi sesi privat dan hak eksekusi. Probe memutar ulang jurnal kecil dengan SQLite sementara. Pengujian layanan remote dan migrasi tiap worker tetap menjadi tanggung jawab scope berikutnya. B02 belum disahkan. Untuk rollback kembalikan perubahan inti, probe dan tes bersama. Tidak ada basis data produk yang dimigrasikan.

## Riwayat main

Repositori bte dari 943ba89. Publikasi langsung ke main tanpa PR atau merge. Commit penutupan dapat dilihat dengan `git log -1 --format=%H -- docs/scope/004-bte-pencatatan-pekerjaan/final-report.md`.

| SHA | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| `41b810353af9e0d978b02224d4c3d1a7e80e9ca8` | architect · design | docs(bte): tetapkan batas transaksi untuk pemulihan per tujuan | `docs/scope/004-bte-pencatatan-pekerjaan.md`, `docs/specs/bte/0002-jurnal-pekerjaan.md` |
| `be1dabf2f03929e744d2a1b7f6be66ba2e8994c4` | develop · journal | feat(bte): catat transisi dan bukti per tujuan dengan pagar versi | `packages/bte/journal.blood`, `packages/bte/journal_tests.blood` |
| `10e9ebd1e0f9f1f428dca64baeac8b2cfe4ea8c5` | develop · journal | test(bte): pulihkan jurnal SQLite setelah penghentian paksa | `README.md`, `apps/probe/journal.blood`, `apps/probe/main.blood`, `docs/scope/004-bte-pencatatan-pekerjaan/bugs/BUG-001.md`, `tests/macos/journal.py`, `tests/macos/verify.py` |
| `615b4a7ad1a1e4d7e7407d187f43a424db9ae6e9` | develop · journal | docs(bte): catat bukti pemulihan dan verifikasi jurnal | `docs/scope/004-bte-pencatatan-pekerjaan.md`, `docs/scope/004-bte-pencatatan-pekerjaan/development-report.md`, `docs/specs/bte/0002-jurnal-pekerjaan.md` |
| `7de371f0b54089fdd8018f187ab2a7eb42ce4225` | develop · journal | docs(scope): tandai hasil pengembangan dan verifikasi 004 | `docs/scope/004-bte-pencatatan-pekerjaan.md` |
| `940c2bce99e376b053a9abf1db17b15eb6cac37f` | review · journal | docs(review): catat dua temuan tindakan pemulihan | `docs/scope/004-bte-pencatatan-pekerjaan/review-report.md` |
| `680833074b597c70601da1a6fd68a835ff1d1861` | develop · journal | fix(bte): pertahankan isolasi saat hasil perlu direkonsiliasi | `docs/scope/004-bte-pencatatan-pekerjaan/bugs/BUG-002.md`, `packages/bte/journal.blood`, `packages/bte/journal_tests.blood` |
| `879a85c5548b87c738dfb7894771680066df4838` | develop · journal | test(bte): periksa tenggat dan tindakan saat retry habis | `docs/scope/004-bte-pencatatan-pekerjaan/bugs/BUG-003.md`, `packages/bte/journal_tests.blood` |
| `7acdd0304ec76b540acf57848a34d7422a9de1a5` | develop · journal | docs(bte): catat pemeriksaan ulang tindakan pemulihan | `docs/scope/004-bte-pencatatan-pekerjaan/development-report.md` |
| `49909727aef34cb7eb74a74e7df7dad6f0dc45e5` | review · journal | docs(review): setujui jurnal setelah perbaikan tindakan pemulihan | `docs/scope/004-bte-pencatatan-pekerjaan.md`, `docs/scope/004-bte-pencatatan-pekerjaan/review-report.md` |
| `15d7b7f61c4364c21f05148ec3dfab0e60055193` | test · journal | docs(test): catat hasil penerimaan jurnal pada macOS | `docs/scope/004-bte-pencatatan-pekerjaan.md`, `docs/scope/004-bte-pencatatan-pekerjaan/test-report.md` |
