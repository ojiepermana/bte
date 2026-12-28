# Verifikasi pengembangan 002

Astra menulis implementasi dan uji di sesi utama pada macOS 27.3.1 arm64, Python 3.9.6 dan Blood 0.0.23. Perintah dijalankan dari root. Skrip f97fa65 dan uji 0120341.

| Kriteria | Perintah | Harapan dan hasil | Exit |
|---|---|---|---|
| AC-1 | `python3 tools/check.py` | PASS bte, bdsm, btfs dan workspace. Nol temuan lint. Kedua host serta probe terbangun. | 0 |
| AC-1 | `python3 tests/macos/workspace.py` | Dua checkout f97fa65 bersih setelah empat target lulus di masing masing checkout. | 0 |
| AC-2 | Skrip yang sama dengan injeksi sintaks di salinan | FAIL pada check untuk bdsm, btfs dan bte secara terpisah. Host sehat tetap dapat dibangun. | 1 tiap kasus negatif |
| AC-3 | Skrip yang sama tanpa apps, shared, workspace.blood dan package.lock | BTE luring menjalankan dua tes, keduanya lulus. | 0 |

Subagent Developer Sol memeriksa 42d7190. `python3 tools/check.py bte` lulus dengan dua tes, lalu gagal dengan exit 1 dan `FAIL [bte] test` saat asersi offset dibalik di salinan privat. Panduan tiga target kini mengarah ke skrip lengkap. Tidak ada data produk atau jendela yang digunakan.
