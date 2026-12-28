# Pengembangan 003

Astra menulis kode dan tes pada main. [Keputusan](../../specs/bte/0001-kontrak-transfer.md) mencakup masukan pemeriksaan silang Architect mengenai identitas, masa berlaku, kapasitas bersama dan urutan tujuan. Sumber implementasi akhir pada fcd7248.

| Kriteria | Perintah atau percobaan | Hasil |
|---|---|---|
| AC-1 | `blood run probe.main` dan `blood map --deps probe bte` | Keluar 0. Adapter 7 diterima, satu dependensi BTE dengan 19 simbol. Tes menolak adapter kosong dan empat versi mayor berbeda. |
| AC-2 | [Probe](../../../apps/probe/main.blood) dengan linkat dan fstatat | Keluar 0. Dua nama untuk inode yang sama ditolak. Revisi berubah menghentikan lanjut dan bukti lama meminta pembaruan. |
| AC-3 | `blood run probe.main` pada salinan sementara dengan dua sisi remote sintetis dan data 4 byte | Keluar 0. Pada ruang bersama 100, margin 93 memberi Space, margin 92 Ready dan ukuran kosong Unknown. |
| AC-4 | Probe dan [tes](../../../packages/bte/contract_tests.blood) | ID 42 digunakan kembali. Aturan baru ditolak, rencana lama tetap bernilai 1 di probe. Dua tujuan 60 byte ditahan pada kapasitas 100. |

`python3 tools/check.py` keluar 0 untuk keempat target, 9 tes luring lulus tanpa cache. `python3 tests/macos/verify.py` keluar 0. Kedua jendela terbuka dan membaca kembali 101 dan 202 setelah restart. SQLite sementara tetap menolak penanda pecahan dan berkas rusak. Probe hanya menautkan libSystem. Tidak ada perubahan dependensi.

Subagent Developer Sol high mengulang pemeriksaan BTE dan probe di salinan privat pada fcd7248, keduanya keluar 0. Tidak ada perubahan dari subagent.

## Perbaikan cakupan pada 106f635

[BUG-001](bugs/BUG-001.md) mencatat pembuktian dua celah review dan pengujian mutasi. `python3 tools/check.py bte` lulus 11/11 setelah penambahan tes. Implementasi dan probe tetap identik dengan fcd7248.
