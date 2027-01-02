# Review scope 053, 2027-01-02 · Arsip 4cd0a0c

**Reviewed by**: Codex (penulis Astra dan Sol)
**Scope**: 11 berkas, d53ec02 terhadap 0dc2b69
**Verdict**: Changes requested

## Summary

Empat adapter dibatasi untuk fixture lokal dan tidak diaktifkan untuk produksi. Pemulihan mengikat niat ke profil dan bukti isi, sedangkan kasus BUG-001 menambahkan pemeriksaan batal sebelum PUT SharePoint. Dua perilaku Swift yang sah belum ditangani sesuai kontrak daftar dan jenis objek.

## Major

### 🟠 Manifest Swift diterima sebagai objek biasa, `providers/p2/HTTP.swift:85`

**Problem**: `children()` hanya memeriksa `content_type` dan tidak memeriksa metadata manifest. Manifest statis maupun dinamis dapat memakai `application/octet-stream`. Dokumentasi resmi [Object Storage](https://docs.openstack.org/api-ref/object-store/) menjelaskan penanda `X-Static-Large-Object` dan `X-Object-Manifest` pada metadata objek.

**Why it matters**: Scope secara eksplisit mengecualikan manifest. Pembacaan dan pembuktian dapat memproses objek gabungan sebagai berkas biasa meskipun identitas dan sumber isinya bergantung pada segmen lain.

**Suggested fix**: Periksa metadata objek yang terikat pada revisi sebelum menerima dan membaca objek. Tahan manifest statis dan dinamis serta metadata yang tidak dapat dipastikan. Tambahkan fixture lokal untuk kedua jenis dan kasus perubahan revisi.

### 🟠 Daftar Swift kosong ditolak, `providers/p2/HTTP.swift:84`

**Problem**: `request()` menuntut status 200, sementara [API Object Storage](https://docs.openstack.org/api-ref/object-store/) juga menetapkan 204 sebagai respons berhasil untuk container kosong. Fixture saat ini selalu mengirim 200 dengan daftar JSON, termasuk daftar kosong.

**Why it matters**: Akar Swift baru yang kosong tidak dapat didaftar dan pemeriksaan sebelum pembuatan berhenti, sehingga operasi tulis pertama gagal walaupun akses dan tujuan sah.

**Suggested fix**: Terima 204 hanya untuk daftar Swift yang memang kosong dan representasikan sebagai daftar kosong. Uji daftar dan pembuatan pertama pada fixture 204, serta tetap tolak respons rusak.

## Strengths

- BUG-001 ditangani dengan pemeriksaan sebelum PUT dan uji batal ketika sesi berhasil maupun ketika respons sesi hilang.
- Niat disimpan sebelum efek, pemulihan memakai satu penulis, dan tes memeriksa dua kali pemulihan serta jumlah efek.
- Token dan endpoint fixture dibatasi lokal, dengan kualifikasi akun nyata tetap terbuka.

## Test coverage

Fixture mencakup empat layanan, hak, korupsi, konflik, perubahan revisi, gangguan dan pemulihan. Fixture Swift belum mencakup status 204 untuk container kosong atau metadata manifest statis dan dinamis. Review ini tidak menjalankan ulang suite.

## Review ulang independen pada c395d23

**Reviewed by**: Codex (penulis Astra dan Sol)
**Scope**: 12 berkas, c395d23 terhadap basis dan merge base 0dc2b69
**Verdict**: Approve

Review ulang mencakup AC1 sampai AC4 pada batas fixture lokal dan tidak menemukan blocker atau major baru. Putusan ini hanya untuk perubahan lokal, bukan kualifikasi atau aktivasi layanan nyata. Temuan awal di atas tetap disimpan sebagai riwayat.

### Verifikasi temuan awal

1. Manifest Swift: `children()` sekarang meminta metadata HEAD bersyarat untuk setiap entri, memeriksa ETag dan ukuran, lalu menahan header manifest statis maupun dinamis. Fixture mencakup kedua header serta ETag HEAD yang berubah. Pemeriksaan ini memenuhi batas snapshot fixture yang ditetapkan; perilaku operator nyata tetap memerlukan kualifikasi.
2. Container Swift kosong: respons 204 tanpa badan diubah menjadi daftar kosong hanya pada daftar Swift. Fixture menguji daftar kosong dan publikasi pertama serta menahan respons 200 dengan badan kosong.

### Bukti dan cakupan

- AC1: grant terikat profil dan masa berlaku, hak tiap aksi diperiksa, tujuan HTTP dibatasi loopback dan token bersifat sintetis. Fixture menguji hak yang hilang, profil luar dan akar bersama.
- AC2: daftar dibatasi dan diperiksa terhadap nama atau ID ganda, pembacaan memeriksa snapshot sebelum dan sesudah serta hash isi penuh. Fixture mencakup halaman rusak, perubahan revisi, korupsi dan batas ukuran.
- AC3: niat dan pemeriksaan konflik mendahului pembuatan, tanda terima diikat ke identitas dan revisi, kemudian hasil dibaca kembali. Fixture menguji konflik dan perubahan satu byte.
- AC4: kunci penulis dan jurnal sinkron membatasi pemulihan; respons hilang tidak memicu pengiriman ulang buta. Fixture menguji proses berhenti, pembatalan, pemulihan dua kali dan hitungan efek. Kasus pembatalan sesi SharePoint menguji bahwa isi tidak dikirim setelah veto.

Suite tidak dijalankan ulang oleh reviewer ini. Hasil eksekusi dan regresi adalah bukti terpisah pada laporan uji. Daftar per AC dalam dokumen scope tetap mensyaratkan kualifikasi eksternal, termasuk izin dan perilaku layanan nyata.

## Review independen integrasi pada 51f5dff

**Reviewed by**: Codex (penulis Astra dan Sol)
**Scope**: 15 berkas, 51f5dff terhadap basis dan merge base bd08f7a
**Verdict**: Approve

### Summary

Review mencakup integrasi scope 053 pada sumber gabungan dan kontrak AC1 sampai AC4 dalam batas fixture lokal. Tidak ditemukan blocker atau major pada integrasi. Persetujuan ini tidak membuktikan perilaku layanan eksternal dan tidak mengizinkan aktivasi produksi.

### Strengths

- Lima berkas adapter dan dua berkas uji P2 sama dengan arsip 4cd0a0c. Penomoran spesifikasi 0012 dan tautan scope selaras dengan basis integrasi.
- Probe gabungan tetap menyediakan cabang `integrity` dan `multipart` yang dipakai P2, tanpa benturan dengan cabang executor, source dan gcs.
- Hak, pembatasan loopback, tanda terima, hash penuh dan pemulihan diuji dengan fixture sintetis. Matriks scope mempertahankan kualifikasi eksternal sebagai pekerjaan terbuka.

### Test coverage

Fixture mencakup empat layanan, hak yang hilang, daftar, pembacaan, konflik, korupsi, pembatalan, respons hilang dan dua pemulihan. Bukti eksekusi pada sumber gabungan dicatat terpisah dalam laporan pengembangan. Reviewer memeriksa diff, kontrak probe, spesifikasi dan laporan, serta menjalankan `git diff --check bd08f7a..51f5dff`; reviewer tidak menjalankan ulang suite. Bukti layanan nyata tetap memerlukan kualifikasi per AC dalam dokumen scope.
