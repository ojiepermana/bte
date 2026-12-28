# Pengujian akhir 002

Tester Sol menjalankan `python3 tests/macos/workspace.py` pada main b5c0482d28bb8fa15cfb16c78e7e414c504a2423. Exit 0 pada macOS 27.3.1 (26C91) arm64, Python 3.9.6, Blood 0.0.23 (d1b78d0b, store ce5d0f30).

| Kriteria | Skenario dan harapan | Hasil pengamatan | Exit |
|---|---|---|---|
| AC-1 | `python3 tools/check.py` konsisten pada dua klon lokal bersih | Keduanya lulus. BTE 2/2, nol temuan lint, build BDSM, BTFS dan probe berhasil. Status Git tetap bersih. | 0 |
| AC-2 | Sintaks rusak harus menyebut target dan tahap | FAIL [bdsm] check, FAIL [btfs] check dan FAIL [bte] check. Host sehat lulus sendiri di kedua arah. | 1 tiap kegagalan, 0 tiap host sehat |
| AC-3 | `python3 tools/check.py bte` tanpa apps, shared, workspace.blood dan package.lock | Check, lint dan dua tes lulus dengan BLOOD_OFFLINE=1 dan cache paket baru. | 0 |

Semua skenario yang diwajibkan lulus. Lalu lintas jaringan tidak diukur secara terpisah. Uji grafis di luar cakupan. Diff sejak e6b310c hanya berisi laporan review. `git diff --check 8611922 HEAD` keluar 0 dan status akhir bersih.
