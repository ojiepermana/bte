# Review, main, 2027-01-02

**Reviewed by**: Terra high (author: Astra dan Sol)
**Scope**: 35 file, scope 016 terhadap 9a62e8138b6756a6502f88faa8265d8e4664277e
**Verdict**: Changes requested

## Summary
Perubahan menambahkan Site Dropbox, pemulihan berdasarkan identitas dan revisi, serta pemisahan pengembangan lokal dari kualifikasi resmi. Kedua temuan cakupan review sebelumnya telah ditangani melalui fixture respons 206 salah dan navigasi folder serta halaman lanjutan. Satu cabang file kosong yang dapat diuji secara lokal masih belum dibuktikan.

## Major
### 🟠 Jalur file kosong belum diuji, `apps/bdsm/segments.inc:392`
**Problem**: File Dropbox berukuran nol melewati permintaan rentang dan langsung memasuki verifikasi khusus melalui `completeProbe`. Spesifikasi 0005 mensyaratkan pemeriksaan metadata dan content hash tanpa Range, tetapi fixture `tests/macos/site.py:35` hanya menghasilkan file berukuran nonnol, termasuk mode 100 GB. Tidak ada pengujian yang membuktikan cabang ini atau penolakan hash kosong yang salah.
**Why it matters**: Berkas kosong merupakan masukan sah yang mengambil jalur berbeda dari seluruh kasus transfer yang telah diuji. Kesalahan di penanganan hash atau publikasi akan luput dari gate lokal, walaupun perilakunya dapat diuji dengan server sintetis tanpa Dropbox resmi.
**Suggested fix**: Tambahkan fixture file kosong dengan hash Dropbox yang dihitung secara independen. Periksa metadata, tidak adanya permintaan isi atau Range, dan publikasi file kosong; tambahkan kasus hash tidak cocok yang tidak boleh dipublikasikan.

## Strengths
- Build biasa menolak host dan kunci Dropbox; hanya build kualifikasi yang membuka host resmi.
- Respons 206 dengan rentang, metadata dan encoding salah kini diuji terhadap parsial persisten; pengujian folder dan cursor juga memeriksa pilihan lintas akun dan halaman lama.
- Uji lokal mencakup putus aktif, revisi berubah tanpa permintaan isi, pemulihan sepuluh pekerjaan dan migrasi v4 yang terinterupsi.

## Test coverage
Review ini memeriksa diff 35 file dan inventaris untracked yang kosong; suite tidak dijalankan ulang dalam review ini. Dua temuan review sebelumnya telah ditangani pada `tests/macos/site.py` dan hasilnya tercatat dalam laporan pengembangan. File kosong masih memerlukan bukti lokal. Kualifikasi Dropbox resmi dan Keychain nyata tetap tertunda dan tidak dinyatakan lulus.
