# Review, main, 2026-12-28

**Reviewed by**: review012, gpt-6.2-sol (author on gpt-6.3-astra)
**Scope**: 12 berkas, main a325073 terhadap origin/main eee56eb
**Verdict**: Changes requested

## Summary

Kendali per tujuan menyatukan versi perintah, izin mulai, jadwal dan pembatalan dengan jurnal pekerjaan. Regresi BUG-001 dan BUG-002 lulus. Pekerjaan aktif yang kehilangan pemilik serta gangguan dengan efek meragukan masih bisa terkunci permanen. Pembatasan server juga bisa membiarkan paralelisme host tetap tinggi.

## Major

### 🟠 Worker pengganti gagal mengambil pekerjaan aktif yang terputus, `packages/bte/control.blood:274`

**Problem**: Hentikan proses setelah operasi probe 1, 10, 11. Pekerjaan masih aktif ketika jurnal diputar ulang. Gerbang jadwal menolak fase aktif di `packages/bte/schedule.blood:23`. Pengambilalihan di baris 277 hanya menerima fase terkait niat publikasi. Checkpoint di baris 161 mensyaratkan generasi lama. Permintaan batal saat aktif juga menunggu checkpoint itu.

**Why it matters**: Kontrak 0002 mensyaratkan pemilik baru dengan generasi meningkat setelah proses lama berhenti. Worker baru terpaksa memakai identitas lama untuk keluar dari fase aktif. Ini menghambat pemulihan sesudah 72 jam luring dan penyelesaian batal sebelum publikasi.

**Suggested fix**: Sediakan pengambilalihan eksklusif untuk fase aktif yang terputus. Pertahankan checkpoint dan jeda, tuntaskan batal bila aman, dan periksa kembali kelayakan sebelum kerja baru. Uji restart sebelum publikasi dengan generasi baru, penolakan pemilik lama, jendela berikut, jeda dan batal.

### 🟠 Efek meragukan saat transfer terkunci meski bukti baru tersedia, `packages/bte/control.blood:246`

**Problem**: Gangguan saat transfer dengan efek mungkin terjadi masuk fase tertahan sebelum ada niat publikasi. Rekonsiliasi pada baris 191 membutuhkan niat terbuka dan fase publikasi, rekonsiliasi atau verifikasi. Retry pada baris 85 dan pengambilalihan pada baris 277 juga menolak fase tertahan. Batal memasang veto tetapi pekerjaan tetap tertahan, bahkan setelah adapter memastikan efek absen.

**Why it matters**: Siklus di bagian 4 PRD memerlukan jalan dari tertahan menuju rekonsiliasi saat bukti baru datang. Pekerjaan ini tidak pernah dapat dilanjutkan atau dibersihkan secara sah.

**Suggested fix**: Bedakan penahanan karena efek meragukan dari luapan waktu. Terima bukti adapter untuk gangguan terkait dengan pagar versi, identitas dan generasi. Pertahankan penahanan bila masih ragu, dahulukan batal bila efek terbukti absen dan tetap hormati tenggat. Uji bukti baru sebelum dan sesudah batal serta penolakan bukti lama.

### 🟠 Pembatasan host terlewat saat efek meragukan, `packages/bte/control.blood:253`

**Problem**: Pengurangan batas host hanya terjadi di cabang penjadwalan retry. Uji `packages/bte/control_tests.blood:138` mengonfirmasi insiden pembatasan dengan efek mungkin terjadi mengembalikan 8 dari batas awal 8. Kasus batal yang bertepatan dengan pembatasan juga melewati pengurangan.

**Why it matters**: AC-5 mewajibkan pengurangan paralelisme saat server membatasi. Pekerjaan lain di host yang sama masih memperoleh delapan slot walaupun batas efektif seharusnya empat.

**Suggested fix**: Hitung pengurangan untuk setiap insiden pembatasan yang diterima, terpisah dari kelayakan retry pekerjaan tersebut. Uji efek mungkin terjadi dan batal, termasuk replay versi yang sama agar batas turun sekali saja.

### 🟠 Jalur isolasi hasil rusak belum diuji, `packages/bte/control.blood:221`

**Problem**: Uji memeriksa versi yang berbeda saat baca balik. Cabang bukti rusak setelah publikasi dan gangguan integritas saat aktif di baris 244 belum diuji.

**Why it matters**: Kedua jalur memutuskan apakah hasil yang gagal verifikasi dapat kembali bekerja atau dibersihkan. Regresi dapat mengizinkan percobaan baru sebelum investigasi.

**Suggested fix**: Uji kedua jalur hingga isolasi, penolakan retry dan pembersihan, termasuk bila batal sudah tercatat. Periksa veto sumber dan pastikan bukti rusak tidak menghasilkan sukses.

## Strengths

- Probe memeriksa identitas dan isi berkas nyata setelah SIGKILL serta mempertahankan sumber dan bagian asing.
- Regresi BUG-001 membuktikan pembatalan sesudah bukti absen dan melarang penggunaan ulang niat lama. BUG-002 menguji batas tepat maksimum serta luapan satu milidetik.

## Test coverage

Saya menjalankan `python3 tools/check.py bte` dengan hasil 29 dari 29 lulus dan lint bersih. `python3 tests/macos/control.py` lulus di direktori sementara privat, termasuk dua penulis, pembatalan setelah restart, antre ulang dan luapan. Temuan di atas mencatat cabang yang belum tercakup dan satu ekspektasi pengujian yang berlawanan dengan AC-5.

# Review ulang, main, 2026-12-28

**Reviewed by**: review012b, Codex (penulis Astra)
**Scope**: 16 berkas, main 0a16640 terhadap origin/main eee56eb
**Verdict**: Approve with nits

## Ringkasan

Keempat temuan mayor ditutup. Pengambilalihan aktif mempertahankan checkpoint dan jeda. Pekerjaan dengan efek meragukan dapat menerima bukti absen setelah pergantian pemilik. Pengurangan batas host berlaku sekali per versi dan kedua jalur isolasi kini memiliki regresi.

## Minor

### 🟡 Simulasi jam berulang belum tersimpan sebagai regresi, `tests/macos/control.py:94`

**Masalah**. Uji Jakarta memeriksa tengah malam dan 72 jam luring. Perubahan batas UTC dengan nomor kejadian yang sama di `packages/bte/control.blood:125` belum diuji otomatis.

**Dampak**. Jika pemeriksaan batas dihapus, host dapat menggeser jendela saat jam lokal berulang dan memberi izin kerja di luar jendela semula.

**Saran**. Simpan dua waktu 01.05 di America/New_York pada 1 November 2026 dengan fold 0 dan 1. Setelah checkpoint berhenti, periksa penolakan jendela yang digeser satu jam dan penerimaan kelanjutan dengan jendela asli.

## Kekuatan

- BUG-003 ditutup di `packages/bte/control.blood:308`. Probe takeover menolak generasi lama, mempertahankan jeda dan menerbitkan dari rentang lama pada jendela baru. Uji di `packages/bte/control_tests.blood:204` juga membuktikan penyelesaian batal.
- BUG-004 ditutup di `packages/bte/control.blood:289`. Uji baris 215 di control_tests.blood menolak bukti basi dan duplikat, memeriksa batas 4999 dan 5000 ms serta mendahulukan batal.
- BUG-005 ditutup di `packages/bte/control.blood:253`. Uji baris 138 dan 248 di control_tests.blood membuktikan batas 8 turun menjadi 4 saat efek meragukan maupun batal, lalu replay ditolak.
- Uji isolasi di `packages/bte/control_tests.blood:253` meliputi transfer dan publikasi dengan maupun tanpa batal. Keempat kombinasi menolak retry dan pembersihan serta mempertahankan hasil kosong.

## Cakupan uji

Saya menjalankan `python3 tools/check.py bte` dengan 33 dari 33 lulus dan lint bersih. Sepuluh skenario `python3 tests/macos/control.py` lulus dalam direktori sementara privat. Saya juga menjalankan simulasi jam berulang di atas melalui probe dan SQLite privat. Untuk kejadian 1, waktu 1793513100000 dengan awal yang digeser menghasilkan kode 6 dan versi tetap 4. Waktu yang sama dengan awal asli 1793509500000 menghasilkan kode 1 dan versi 5. Pemeriksaan `git diff --check` bersih.
