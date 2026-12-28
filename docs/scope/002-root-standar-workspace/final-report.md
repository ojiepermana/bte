# 002 · Standar workspace

Ketiga kriteria [0002](../../specs/_root/0002-standar-workspace.md) lulus di Mac arm64. Dua checkout bersih memberi hasil sama. Kegagalan menyebut target dan tahap. BTE lulus tanpa desktop, UI atau cache paket.

[Perintah](../../../README.md#pemeriksaan-workspace) · [Pengembangan](development-report.md) · [Review independen](review-report.md) · [Uji penerimaan](test-report.md)

## Pelaksanaan

Astra (gpt-6.3-astra medium) memimpin dan menulis standar, implementasi dan tes di sesi utama. Subagent Architect Astra xhigh memeriksa asumsi. Developer Sol medium memvalidasi implementasi. Reviewer Sol high menyetujui e6b310c tanpa temuan. Tester Sol medium menjalankan suite pada b5c0482. Seluruh Sol memakai gpt-6.2-sol. Model dan tingkat penalaran diverifikasi dari turn_context Codex.

Revisi workflow pada gate pengembangan, review dan tes adalah `d2b8630b8c7f6794a341cef611f9ad0a960b1f89d9cf3a2c169bfe5f03d6672c`. Setelah review hanya laporan dan status dokumentasi berubah. Checkpoint lokal mengadopsi centang terbukti saat status akhir diselaraskan.

## Batas dan pemulihan

Pengujian terbatas pada satu Mac. Paket desktop mungkin perlu diunduh pada build pertama. Jalur per host perlu mengikuti perubahan dependensi. Uji ini tidak menilai rilis atau perilaku jendela. Tidak ada migrasi. Untuk membatalkan, kembalikan skrip dan dokumentasi scope ini tanpa mengubah aplikasi. Publikasi melalui push biasa ke main tanpa PR atau merge.

## Riwayat main

Commit awal memakai Scope-Id pendek 002. Sejak bukti desain, trailer memakai nama lengkap direktori scope. SHA penutupan tersedia dari `git log -1 --format=%H -- docs/scope/002-root-standar-workspace/final-report.md`.

| SHA | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| `632916d1659d5d31462395ee42d9d9f3a167a711` | architect · design | docs(root): tetapkan standar pemeriksaan workspace Blood | `AGENTS.md`, `CLAUDE.md`, `apps/bdsm/AGENTS.md`, `apps/bdsm/CLAUDE.md`, `apps/btfs/AGENTS.md`, `apps/btfs/CLAUDE.md`, `apps/probe/AGENTS.md`, `apps/probe/CLAUDE.md`, `docs/scope/002-root-standar-workspace.md`, `docs/specs/_root/0002-standar-workspace.md`, `packages/bte/AGENTS.md`, `packages/bte/CLAUDE.md`, `shared/desktop/AGENTS.md`, `shared/desktop/CLAUDE.md` |
| `475a695831bfdb5748a914c3f57de0f679c6bd30` | architect · design | docs(root): catat validasi isolasi paket untuk scope 002 | `docs/specs/_root/0002-standar-workspace.md` |
| `f97fa65b2b3b8b2d5a57b856b8ca3ce6e651bad0` | develop · workspace | feat(root): periksa target Blood secara terpisah dan gabungan | `README.md`, `tools/check.py` |
| `0120341bf04ca57f507884e130daf995fcf7cb0e` | develop · workspace | test(root): buktikan isolasi target pada dua checkout bersih | `tests/macos/workspace.py` |
| `42d71901897ddad933227bb7dee936f3a1f37a42` | develop · workspace | docs(root): tautkan perintah standar dan uji checkout | `AGENTS.md` |
| `e6b310c7241801cd3d6df34a05a3039fc5739685` | develop · workspace | docs(root): selaraskan panduan target dan bukti pengembangan | `apps/bdsm/AGENTS.md`, `apps/btfs/AGENTS.md`, `docs/scope/002-root-standar-workspace/development-report.md`, `packages/bte/AGENTS.md` |
| `b5c0482d28bb8fa15cfb16c78e7e414c504a2423` | review · workspace | docs(review): catat persetujuan independen standar workspace | `docs/scope/002-root-standar-workspace/review-report.md` |
| `25cbb2775ef46ab97d4be0d9c1e0054ecdf8ae36` | test · workspace | docs(test): catat kelulusan standar workspace di Mac arm64 | `docs/scope/002-root-standar-workspace/test-report.md` |
