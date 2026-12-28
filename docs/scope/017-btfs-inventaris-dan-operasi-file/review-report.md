# Review, main, 2026-12-28

**Reviewed by**: gpt-6.2-sol (penulis gpt-6.3-astra)
**Scope**: 16 berkas, main 8c5bb5a..f4c1deb, tugas files
**Verdict**: Changes requested

## Summary

Worker memegang revisi, urutan halaman dan persetujuan perubahan lokal. Saya menemukan batas waktu terlampaui pada halaman terakhir inventaris besar yang masih di bawah batas entri. Folder yang gagal dibaca juga muncul dua kali di panel.

## Major

### 🟠 Pemeriksaan akhir melampaui tenggat panel, `apps/btfs/inventory.m:141`

**Problem**: Setelah antrean habis, `stable` di baris 105–119 membuka ulang seluruh rantai direktori untuk tiap entri dalam satu permintaan. Batas 16 langkah per halaman hanya berlaku saat enumerasi. Saya membangun `btfs.main` dan memakai Profile, fixture serta request dari tests/macos pada pohon privat berisi satu file contoh dan 300 direktori berturut-turut bernama `a` dengan 9.000 file kosong di direktori terakhir. Sesudah halaman 637 memuat akumulasi 9.290 baris, halaman 638 habis waktu setelah 5,002 detik. Dua percobaan menghasilkan socket.timeout.

**Why it matters**: Panel memberi waktu tiga detik di `apps/btfs/worker.c:510`. Pengguna kehilangan jawaban akhir pada pohon stabil di bawah batas 9.999 entri. Panel menahan tindakan dan pencarian baru mengulang kegagalan yang sama. Worker tunggal juga menunda permintaan lain. AC-2 mensyaratkan hasil akhir yang bisa diperiksa dan spesifikasi 0004 membatasi pekerjaan tiap permintaan.

**Suggested fix**: Jadikan verifikasi akhir fase berhalaman dengan anggaran kerja per permintaan. Gunakan kembali deskriptor induk untuk saudara yang sedang diperiksa. Pertahankan status parsial, pilihan, pembatalan dan penolakan mutasi sampai seluruh revisi diperiksa. Uji pohon dalam melalui IPC dengan tenggat panel serta perubahan file ketika verifikasi berlangsung.

## Minor

### 🟡 Dua baris untuk satu folder yang gagal dibaca, `apps/btfs/inventory.m:153`

**Problem**: Saat menemukan folder, worker sudah mengirim baris berisi atribut. Jika pembukaan untuk rekursi gagal, ia mengirim baris baru dengan path yang sama dan hanya alasan. Panel menambahkan keduanya di `apps/btfs/inventory_ui.inc:70`. Pada profil sintetis, satu direktori mode 0100 menghasilkan dua baris identik pada kolom path, satu berjenis Folder dan satu tanpa jenis dengan alasan kegagalan.

**Why it matters**: Pemulihan pilihan berdasarkan path menyorot kedua baris. Pengguna melihat satu pilihan pada total dan dua baris terpilih. Uji exceptions menyusun kamus berdasarkan path sehingga duplikasi hilang dari pemeriksaan.

**Suggested fix**: Perbarui baris asli berdasarkan path dengan atribut dan alasan. Uji satu baris per path sebelum konversi ke kamus, termasuk kegagalan yang tiba pada halaman berikutnya.

## Strengths

- Worker mengikat persetujuan sekali pakai pada revisi objek dan profil, lalu memeriksa ulang leluhur dan reservasi selama transaksi penulis.
- Panel membandingkan revisi file pilihan dengan rencana Salin sebelum meminta persetujuan untuk subset parsial.

## Test coverage

Uji terkonfigurasi melalui test-preferences.json dan skrip macOS. Saya meninjau cakupan AC-1 sampai AC-4 di inventory.py serta panels_ui.m dan bukti pengembang di development-report.md. Uji tersebut mencakup filter, symlink, pembatalan, halaman lompat, jumlah unik, checksum, persetujuan produksi sintetis, perubahan izin, revisi dan reservasi sumber setelah worker dihentikan.

Saya menjalankan build serta pemeriksaan IPC tambahan pada direktori sementara privat di macOS arm64. Pemindaian nonrekursif selesai dan worker menahan penghapusan folder berisi file. Pohon 45 tingkat dengan 9.800 file kosong menyelesaikan halaman akhir dalam 0,856 detik. Dua kasus di atas perlu masuk regresi. Seluruh bukti tinjauan berasal dari berkas lokal sintetis.
