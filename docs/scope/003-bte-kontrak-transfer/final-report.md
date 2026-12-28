# 003 · Kontrak transfer

Ketiga fitur selesai. AC-1 sampai AC-4 dalam [0001](../../specs/bte/0001-kontrak-transfer.md) lulus. Probe menolak dua nama untuk satu file nyata. Simulasi menghitung biaya tanpa menulis. Rencana membekukan revisi dan tujuan, lalu mengembalikan ID lama untuk replay identik.

[Pengembangan](development-report.md) · [Review dan persetujuan](review-report.md) · [Pengujian](test-report.md) · [Panduan API](../../../README.md#kontrak-transfer-bte)

## Bukti dan pemilik

Astra gpt-6.3-astra medium memimpin dan menulis spesifikasi, implementasi, tes dan dokumentasi di sesi utama. Architect Astra xhigh memeriksa draf. Seluruh peran lain memakai subagent gpt-6.2-sol. Model dan tingkat penalaran sesuai turn_context Codex.

Developer high memvalidasi fcd7248. Reviewer high meminta dua pengujian tambahan pada 79c03f0. Debugger high membuktikan [BUG-001](bugs/BUG-001.md) dalam satu percobaan. Developer medium memvalidasi 106f635. Reviewer baru high menyetujui 84f2baa. Tester medium meluluskan a34812d dengan 11 tes, dua klon bersih dan empat jendela nyata. Tidak ada temuan terbuka.

Revisi workflow pada gate akhir pengembangan, review dan tes adalah `a64be8b3a1c459185e214e18a28422ee23063428f8cab997982205b337de8cc3`. Sesudahnya hanya laporan, changelog dan progres berubah. Checkpoint lokal mengadopsi centang yang terbukti saat status diselaraskan.

## Batas dan pemulihan

Host menjamin ID kanonik, bukti akses dan urutan pencarian ID. Hanya pembuatan pada nama yang terbukti kosong didukung. Rute remote diuji dengan masukan sintetis. Persistensi ada di 004. B05 dan TF01 memerlukan kandidat paket. Untuk pemulihan kembalikan perubahan library, probe dan tes bersama. Tidak ada migrasi data.

## Riwayat main

Repositori bte dari e57e423. Publikasi langsung ke main tanpa PR atau merge. SHA penutupan dapat diperiksa dengan `git log -1 --format=%H -- docs/scope/003-bte-kontrak-transfer/final-report.md`.

| SHA | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| `347797f619202bc25ff0671b7778c9bed00b9217` | architect · design | docs(bte): tetapkan kontrak transfer per revisi | `docs/scope/003-bte-kontrak-transfer.md`, `docs/specs/bte/0001-kontrak-transfer.md` |
| `8e9d67e5d5287f9ef83192f491752dd5b4c58404` | develop · contract | feat(bte): validasi bukti dan bekukan rencana transfer per revisi | `packages/bte/contract.blood`, `packages/bte/plan.blood` |
| `fcd72489943a28f7190c0e1d44d899d2f392837f` | develop · contract | test(bte): uji kontrak dan alias file nyata melalui probe | `README.md`, `apps/probe/main.blood`, `apps/probe/package.blood`, `apps/probe/read.c`, `packages/bte/contract_tests.blood`, `tests/macos/verify.py` |
| `0f630acfa97e4b303b9cc95c465ce5e590f21e2a` | develop · contract | docs(bte): catat verifikasi kontrak pada Mac arm64 | `docs/scope/003-bte-kontrak-transfer/development-report.md`, `docs/specs/bte/0001-kontrak-transfer.md` |
| `79c03f0e289be8a042ed09321c9e42dd8eae98dc` | develop · contract | docs(bte): tandai tiga hasil implementasi dan verifikasi | `docs/scope/003-bte-kontrak-transfer.md` |
| `cb58e41a2f17d35cc7cda8dd91c01021f0787c55` | review · contract | docs(review): catat dua celah pengujian anggaran rute | `docs/scope/003-bte-kontrak-transfer/review-report.md` |
| `106f635d3ae238359d30fe35bc5d34dab79c1a46` | develop · contract | test(bte): buktikan batas ukuran dan koneksi bersama | `docs/scope/003-bte-kontrak-transfer/bugs/BUG-001.md`, `packages/bte/contract_tests.blood` |
| `84f2baabb6214b235fc8583772e9a31bef0b35b1` | develop · contract | docs(bte): tautkan hasil verifikasi batas rute | `docs/scope/003-bte-kontrak-transfer/development-report.md` |
| `a34812d7cdd131fd7390517c9234bc844eaedb24` | review · contract | docs(review): setujui kontrak setelah kedua celah tes ditutup | `docs/scope/003-bte-kontrak-transfer.md`, `docs/scope/003-bte-kontrak-transfer/review-report.md` |
| `0ad19f35edb9523f1d5da5bbb1644830ebdadef4` | test · contract | docs(test): catat penerimaan kontrak dan regresi macOS | `docs/scope/003-bte-kontrak-transfer.md`, `docs/scope/003-bte-kontrak-transfer/test-report.md` |
