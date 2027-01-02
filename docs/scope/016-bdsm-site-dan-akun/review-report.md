# Review, main, 2027-01-02

**Reviewed by**: Terra high (author: Astra dan Sol)
**Scope**: 34 file, perubahan scope 016 terhadap 9a62e8138b6756a6502f88faa8265d8e4664277e
**Verdict**: Changes requested

## Summary
Perubahan menambahkan Site Dropbox, pemulihan berbasis identitas dan revisi, serta pemisahan eksplisit antara pengembangan lokal dan kualifikasi resmi. Batas produksi dan fixture sintetis terlihat jelas. Dua cabang penting yang dapat diuji lokal belum memiliki bukti perilaku yang memadai, termasuk penolakan respons rentang yang salah sebelum perubahan parsial.

## Major
### 🟠 Penolakan respons 206 yang salah belum dibuktikan, `apps/bdsm/segments.inc:316`
**Problem**: Cabang Dropbox memeriksa metadata respons, Content-Range, ukuran dan encoding sebelum menulis, tetapi fixture `tests/macos/site.py:114` selalu mengirim Content-Range dan Dropbox-API-Result yang cocok. Kasus negatif yang ada mengubah status menjadi 200 atau merusak isi; tidak menguji 206 dengan rentang salah, metadata respons berbeda atau encoding yang tidak sesuai.
**Why it matters**: AC-4 secara eksplisit mensyaratkan respons rentang salah ditolak tanpa mengubah parsial. Pengujian HTTP publik tidak membuktikan pemeriksaan khusus Dropbox maupun integrasinya dengan parsial yang sudah persisten, sehingga gate lokal belum membuktikan kontrak ini.
**Suggested fix**: Tambahkan kasus server loopback yang masing-masing menyajikan 206 dengan rentang/total salah, metadata Dropbox berbeda dan encoding tidak sah; mulai dari parsial yang memiliki receipt, lalu periksa byte, receipt dan progres tetap serta tidak ada publikasi.

### 🟠 Navigasi folder dan halaman lanjutan belum diuji, `apps/bdsm/site.inc:95`
**Problem**: Daftar memiliki cabang `list_folder/continue` dan pembukaan folder melalui ID, tetapi server sintetis `tests/macos/site.py:88` selalu mengembalikan hanya file pada satu halaman dengan `has_more=false` dan tidak menangani endpoint continue. Uji panel hanya menghitung 12 baris dan menutup panel.
**Why it matters**: Jalur pilihan resmi dan pagination bisa rusak tanpa terdeteksi walaupun gate lokal dinyatakan lulus. Ini cabang fungsional AC-1 yang dapat diverifikasi tanpa Dropbox resmi; kualifikasi layanan tetap terpisah.
**Suggested fix**: Latih panel atau IPC worker dengan folder bersarang dan sedikitnya dua halaman, periksa cursor dan ID yang dikirim, kemudian pilih file dari halaman lanjutan dan verifikasi hasil serta isolasi akun.

## Strengths
- Build biasa menolak host dan kunci Dropbox; hanya build kualifikasi yang membuka host resmi.
- Uji lokal meliputi putus aktif, revisi berubah tanpa permintaan isi, pemulihan satu login untuk sepuluh pekerjaan dan migrasi v4 yang terinterupsi.

## Test coverage
Review ini membaca kode dan pengujian, bukan menjalankan ulang suite. Bukti lokal dan kualifikasi eksternal dibedakan dalam dokumen scope; dua cabang di atas memerlukan pengujian lokal tambahan. Hasil layanan Dropbox dan Keychain nyata masih menunggu kualifikasi sebagaimana dicatat.
