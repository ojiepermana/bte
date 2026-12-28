# 010 · Unduhan pertama BDSM

Dua fitur selesai untuk BDSM-003 dan BDSM-007 pada jalur publik lokal. [Spesifikasi 0002](../../specs/bdsm/0002-unduhan-pertama.md), [verifikasi](development-report.md), [tiga tinjauan](review-report.md) dan [uji akhir](test-report.md) mencakup AC-1 sampai AC-4. Sumber yang disetujui dan diuji adalah bc73af7124c0d0b8cde166efb83f7d2ff616b4a2. Revisi teknis sebelum penutupan dokumen adalah `c26947447e331d1f2e075fce16019bcc85f5c08eab690bb37701f3d1adc3affb`.

## Penggunaan

Pilih **Unduhan baru** dan tempel satu URL publik per baris. Tinjau, perbaiki atau lewati setiap baris. Pilih nama baru jika sudah terpakai. Folder harus sudah ada pada volume kerja. HTTP meminta persetujuan tambahan. Pengalihan ditolak. Hasil tetap lokal dengan pilihan Tanpa transfer. **Buka lokasi** meminta Finder memilih file. Hapus riwayat mempertahankan file.

Satu aliran baru per pilihan menggunakan libcurl sistem. SHA256 lokal membuktikan kesesuaian file dengan byte yang diterima. Bila tersedia, worker memeriksa SHA256 dari Digest atau Content-Digest. Hasil tanpa bukti penerbit ditandai terpisah. Verifikasi isi mendahului publikasi. Pemilihan lokasi memeriksa identitas dan ukuran tanpa membaca ulang isi.

## Pemulihan dan batas

Worker menjaga slot dan bagian kerja sampai evaluasi tersimpan. Pendaftaran yang terputus diselesaikan sebelum pemeriksaan global. Setelah rename, hasil hanya diadopsi jika nama, identitas, hak, rentang dan isi cocok. Jeda tanpa aliran hidup memerlukan masukan dan nama baru. Jika bukti rusak, hentikan worker dan simpan database, WAL, penanda, registri, bagian kerja dan hasil. Pulihkan cadangan konsisten dengan paket kompatibel dan periksa ulang hak. Jangan menghapus bukti untuk memaksa restart.

Enam temuan ditangani. Pengukuran waktu respons serentak memakai probe terpisah. Disk penuh disimulasikan dan profil uji tidak membuka Finder. Cakupan AT02, AT04, AT05, AT11 dan AT16 terbatas pada aliran baru, verifikasi, konflik dan kegagalan lokal. Segmentasi, Site, jadwal, otomasi dan distribusi tetap mengikuti scope lanjutan. Belum ada klaim lulus seluruh AT produk.

## Pelaksanaan

Leader Astra menulis desain, kode, tes dan dokumentasi di utas utama. Semua peran pendamping berjalan sebagai subagent. Architect Astra xhigh memeriksa integrasi, Sol high memeriksa silang. Tiga Developer Astra high menguji hasil. Dua Debugger Sol high menyelidiki pelepasan dan urutan pemulihan. Tiga Reviewer Sol high memeriksa diff kumulatif terhadap 5fb21bc. Tester Sol medium menjalankan uji penerimaan. Identitas Astra 6.3 dan Sol 6.2 berdasarkan turn_context Codex.

Repositori bte pada main. Pengiriman langsung ke origin/main tanpa PR atau merge. Commit dokumentasi penutup dapat dilihat lewat `git log -1 --format=%H -- docs/scope/010-bdsm-unduhan-pertama/final-report.md`.

| Commit | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| 3eeeb8dc617edc50edc7d7e611e738ea04ff5d83 | architect · design | docs(bdsm): tetapkan batas unduhan publik dan evaluasi lokal | 010-bdsm-unduhan-pertama.md, 0002-unduhan-pertama.md |
| f12b9bab6cf5d5d86f027f0e0ec172fc2a60053a | develop · download | feat(bdsm): unduh URL publik dan pulihkan publikasi satu kali | main.blood, package.blood, panel.m, public.h, public.m, recovery.c, rights.m, schema.h, store.c, window.blood, worker.c, worker.h, BUG-001.md, 0002-unduhan-pertama.md |
| 6360e09d935d902fb06dce2d01ec1da15902383c | develop · download | test(bdsm): buktikan aliran publik dan pemulihan dengan SIGKILL | 010-bdsm-unduhan-pertama.md, development-report.md, download.py, download_ui.m, worker.py |
| fcec63b20613324cf4cd011bd36960649e2d30c2 | review · download | docs(review): catat hambatan pemulihan dan verifikasi unduhan | review-report.md |
| e7687a367f6ade3c1e9072a4ce4a70970ca0d442 | develop · download | fix(bdsm): pulihkan pendaftaran terputus dan batasi verifikasi per langkah | public.m, rights.m, window.blood, worker.c, BUG-002.md, BUG-003.md, BUG-004.md, BUG-005.md, BUG-006.md, development-report.md, download.py |
| dc4cbbc292666420e6c74af069df49b61dd787bf | review · download | docs(review): catat pembacaan ulang saat membuka lokasi | review-report.md |
| bc73af7124c0d0b8cde166efb83f7d2ff616b4a2 | develop · download | fix(bdsm): pilih lokasi dari identitas hasil tanpa membaca ulang isi | public.m, BUG-005.md, development-report.md, download.py |
| c3e4fcd3779ce1a3c195e3831b8259d5cf8b1b7a | review · download | docs(review): setujui pemulihan dan pemilihan lokasi unduhan | 010-bdsm-unduhan-pertama.md, review-report.md |
| 8c1902693815bb30e7cd8c9055c9ac391e17f302 | test · download | docs(test): catat bukti unduhan publik dan pemulihan 010 | 010-bdsm-unduhan-pertama.md, test-report.md |
