# Review, main, 2026-12-28

**Reviewed by**: Codex (review002, author on gpt-6.3-astra)
**Scope**: 18 berkas, main `e6b310c` terhadap origin/main `8611922`
**Verdict**: Approve

## Summary

Saya meninjau perubahan standar, skrip Python dan uji penerimaan terhadap AC-1 sampai AC-3. Pemeriksaan BTE dapat berjalan sendiri, dan jalur lengkap berhenti pada target serta tahap yang gagal. Hasil uji ulang sesuai dengan kriteria scope 002.

## Strengths

* Pemeriksaan BTE memakai salinan paket mandiri dengan cache paket kosong. Setiap host memakai manifest sementara yang hanya menyertakan host itu dan desktop bersama.
* Skrip membandingkan isi kunci paket sesudah setiap tahap. Saya mengubah salinan sementara saat build BDSM. Blood menyelesaikan build, lalu skrip mengembalikan status 1 dengan pesan `FAIL [bdsm] build: package.lock changed`.

## Test coverage

Saya meninjau uji dua checkout bersih dan hasil eksekusi dalam [laporan pengembangan](development-report.md). Suite menguji kedua arah isolasi host dan menjalankan BTE setelah menghapus aplikasi, komponen bersama, manifest workspace dan kunci paket dari checkout sementara.

Saya mengulang pemeriksaan berikut dengan Blood 0.0.23. Semua perubahan masukan dalam percobaan dilakukan di direktori sementara privat.

| Percobaan | Hasil |
|---|---|
| `python3 tools/check.py bte` | Pemeriksaan tipe dan lint lulus, dua tes lulus, exit 0. |
| Sintaks BDSM rusak pada perintah lengkap | BTE lulus, lalu `FAIL [bdsm] check` dan exit 1. BTFS dan workspace belum dijalankan. |
| Sintaks probe rusak pada target workspace | `FAIL [workspace] check` dan exit 1 dengan lokasi sumber. |
| Kunci tanpa entri UI pada BDSM | `FAIL [bdsm] check` dan exit 1. |
| BTFS dengan kunci valid | Pemeriksaan tipe, lint dan build lulus, exit 0. |
| Kompiler hilang dari PATH | `FAIL [bte] version` dan exit 1. |

`git diff --check 8611922..e6b310c` lulus.
