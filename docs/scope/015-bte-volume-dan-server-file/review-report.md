# Review, main, 2027-01-02

**Reviewed by**: gpt-6.1-terra (penulis gpt-6.3-astra dan gpt-6.2-sol)
**Scope**: 21 berkas, main terhadap 2eaed5b hingga 0d7b110
**Verdict**: Approve

## Ringkasan

Review independen mencakup kontrak 0004–0006, perubahan integrasi scope 015 dan tiga temuan review sebelumnya. Ketiganya telah ditangani dan tidak ditemukan blocker atau major untuk gerbang pengembangan lokal. Verdict ini tidak mengesahkan disk fisik atau NAS. Kualifikasi AC-1 serta aktivasi produksi tetap tertunda.

## Kekuatan

- `shared/macos/servers/Server.c:86` membedakan kemampuan restart menurut arah dan `:89` membatasi izin uji tulis ke unggahan. `tests/macos/servers/loopback.py:244` membuktikan profil hanya baca dapat mengukur unduhan dan unggahan ditolak sebelum kontak.
- `tests/macos/volume_network.py:49` mempertahankan checkpoint 1 MiB kedua arah melewati pelepasan, lalu memeriksa jurnal, isi dan ketiadaan mutasi di `:59`. Koneksi ulang memakai receipt lama atau menahan perubahan identitas pada `:66`.
- `tests/macos/servers/loopback.py:273` menguji server yang berhenti mengirim, mempertahankan bagian untuk rekonsiliasi dan memastikan pekerjaan paralel selesai. `tests/macos/volumes.py:181` memvalidasi identitas sebelum membuat direktori operator, dan `:240` membatasi pembersihan pada objek yang diperiksa.

## Cakupan uji

Review statis memeriksa diff 21 berkas, adapter, kebijakan inti, fixture, spesifikasi dan instruksi repositori. `git diff --check` bersih. Bukti pelaksanaan dan pengulangan yang dicatat tim mencakup layanan loopback, transfer lebih dari 4 GiB, citra APFS, WebDAV serta regresi workspace. Review ini tidak menjalankan ulang seluruh rangkaian tersebut. Uji operator pada disk fisik dan NAS terisolasi masih diwajibkan sesuai `resume-report.md`. Fixture lokal bukan bukti kelulusan perangkat tersebut.

---

## Review sebelumnya (riwayat)

# Review, main, 2027-01-02

**Reviewed by**: gpt-6.2-sol (penulis memakai gpt-6.3-astra)
**Scope**: 18 berkas, main dari 2eaed5b hingga 6ee4a40
**Verdict**: Changes requested

## Ringkasan

Scope 015 menambahkan izin sesi, adapter volume dan tiga protokol server. Pemeriksaan isi lengkap serta isolasi pengujian sudah tampak di kode. Gerbang lokal memerlukan perbaikan pemisahan izin uji baca dan tulis serta bukti putus sambung WebDAV saat pekerjaan masih parsial.

## Major

### 🟠 Izin uji tulis ikut membatasi pengukuran restart baca, `shared/macos/servers/Server.c:85`

**Masalah**. Untuk unduh dengan offset positif dan kemampuan baca belum terukur, mode biasa ditahan oleh baris 86. Mode pengukuran juga ditahan oleh baris 85 jika hak uji tulis server kosong. Unduhan ini membaca sumber remote dan menulis bagian lokal privat. Probe selalu menyediakan hak uji tulis untuk pengukuran yang berhasil di `tests/macos/servers/Probe.c:50`.

**Dampak**. Worker harus meminta izin tulis server untuk mengetahui kemampuan baca profil hanya baca. Ini menghalangi pelaporan terpisah menurut AC-2 di `docs/scope/015-bte-volume-dan-server-file.md:49` dan kontrak hak per arah di `docs/specs/bte/0006-volume-dan-server.md:47`.

**Saran**. Terapkan izin khusus tulis server pada uji unggah. Untuk uji unduh gunakan izin baca profil, snapshot beku, anggaran dan bagian lokal eksklusif. Tambahkan kasus loopback yang mematikan izin tulis dan uji tulis, mengukur lanjut baca sampai isi cocok, lalu membuktikan uji unggah tetap tertahan. Pertahankan penolakan lanjut biasa bila kemampuan arah tersebut belum teruji.

### 🟠 Percobaan saat WebDAV lepas memakai pekerjaan yang sudah selesai, `tests/macos/volume_network.py:37`

**Masalah**. Baris 37 sampai 49 menunggu `exercise` selesai sebelum melepas mount. Di `tests/macos/volumes.py:69` dan `:101`, kondisi `if not mounted` melewati pelepasan saat checkpoint jaringan. Jurnal saat uji lepas sudah berisi unduhan penuh dari baris 105. Saat terhubung kembali, fixture membandingkan isi dan memakai pohon baru.

**Dampak**. Kesalahan pada identitas share atau pemeriksaan bagian saat lanjut pada jaringan dapat lolos dari gate lokal AC-1. Citra APFS menguji jenis volume lain. Kondisi ini dapat diperiksa di loopback sebelum kualifikasi perangkat.

**Saran**. Gunakan checkpoint parsial pada tiap arah di WebDAV privat. Periksa penahanan selama lepas, keutuhan jurnal, isi dan ketiadaan direktori pengganti. Setelah pasang ulang, gunakan receipt yang sama. Periksa kelanjutan bila identitas dan revisi stabil atau penahanan tanpa mutasi jika server memberi identitas baru. Pisahkan hasil persetujuan baru dari bukti lanjut. Pertahankan kualifikasi operator disk fisik dan NAS sebagai pekerjaan terbuka.

## Minor

### 🟡 Batas tanpa kemajuan belum diuji, `tests/macos/servers/loopback.py:158`

**Masalah**. Uji kecil mematikan proses pada 30 detik, sedangkan batas tanpa kemajuan adapter di `shared/macos/servers/Server.c:110` adalah 60 detik. Uji besar memakai aliran aktif. Pembatalan sesudah data mengalir menguji jalur lain.

**Dampak**. Regresi pada batas waktu atau pelepasan handle saat server berhenti mengirim data bisa lolos dari uji lokal.

**Saran**. Tambahkan layanan privat yang berhenti mengirim setelah satu blok. Pakai tenggat harness yang cukup untuk mengamati keputusan adapter atau batas adapter yang diperketat khusus pengujian. Periksa penghentian, status rekonsiliasi, penyelesaian rekan dan jumlah handle akhir.

## Kekuatan

* Pemeriksaan sebelum restart unduhan membandingkan seluruh revisi dengan snapshot dan memeriksa bagian lokal terpisah. Uji perubahan ekor mempertahankan prefiks lama.
* Jalur operator memeriksa induk sebelum membuat direktori acak, memeriksa tabel mount dan membatasi pembersihan ke objek yang diverifikasi. Fixture pengganti memeriksa isi berkas asing sesudah penolakan.

## Cakupan uji

Review statis mencakup diff integrasi, kontrak 0004 sampai 0006, seluruh adapter dan fixture serta laporan pengembangan. Pemeriksaan `git diff --check` bersih. Bukti eksekusi dalam laporan pengembangan berasal dari tim pengembangan. Uji loopback mencakup isi biner, perubahan identitas, pembatalan paralel dan aliran di atas 4 GiB. Kualifikasi disk eksternal fisik dan NAS operator tetap tertunda pada AC-1.
