# 014 · Izin dan koneksi lokal

Dua fitur selesai. [Spesifikasi 0003](../../specs/btfs/0003-izin-koneksi.md) mencakup BTFS-003 dan BTFS-004 untuk lokasi lokal. Progres P0 mencapai 33/81 fitur. Tidak ada keputusan rilis produk.

## Bukti penerimaan

* [Pengembangan](development-report.md) membuktikan AC-1 dan AC-2 lewat profil berversi, uji daftar terpisah dari baca, izin tulis, verifikasi dan pelacakan sisa. AC-3 menahan pekerjaan saat akses putus tanpa berpindah akun.
* [Review](review-report.md) mengonfirmasi perbaikan riwayat sisa, keunikan alias dan pembacaan sampel subfolder. Putusan akhir Approve with nits di b487645.
* [Uji akhir](test-report.md) membuktikan AC-4 dan AC-5 di worker, antrean lama serta panel produksi. Lima perintah keluar 0 di e4d34d3. Uji tambahan manual membedakan izin salin, timpa dan hapus pada batch biasa.

## Pelaksanaan

Leader Astra 6.3 medium menulis spesifikasi, kode dan uji. Mode subagent untuk semua pembantu. Architect Astra xhigh membaca kode dan Sol high memeriksa silang. Tiga validasi Developer Astra high dan lima investigasi Debugger Sol high dijelaskan di laporan pengembangan. Reviewer pertama dihentikan filter platform tanpa putusan. Dua reviewer independen Sol high berikutnya memeriksa seluruh perubahan sejak 4b80e8f. Satu putaran perbaikan. Tester Sol medium menjalankan pengujian nyata. Identitas model dan effort diperiksa melalui turn_context Codex.

Sidik gate pengembangan, review dan uji sebelum penutupan status adalah `b11164f950a8417239b53ce75a74f036d2f208113004b2608c45c3bcdd3fe5fb`. Hanya laporan, centang, status, changelog dan progres berubah setelah pengujian. Status akhir diselaraskan dari bukti dan centang yang telah lulus.

## Batas dan pemulihan

Produksi mulai baca saja. Timpa dan hapus pengguna belum tersedia. Uji tulis hanya membersihkan item tes yang identitasnya cocok. Saat akses putus, periksa bagian dan reservasi sebelum tinjauan ulang. Antrean lama tanpa bukti akar fisik ditahan jika ada profil lokal terkelola. Profil jaringan dan pengujian layanan sebenarnya menyusul. Jika perlu mundur, hentikan worker, pertahankan database, WAL, bagian dan reservasi, lalu pulihkan cadangan konsisten dengan paket yang cocok. Jangan buka v4 dengan penulis lama.

## Riwayat main

Repositori bte, cabang main, tujuan origin/main tanpa PR, merge atau force push. Titik awal 4b80e8ffe6eac46559fe569f74517b10bb70cdd3. Commit penutup berisi laporan ini, status spesifikasi, scope, indeks dan changelog. Periksa SHA penutup dengan `git log -1 --format=%H -- docs/scope/014-btfs-izin-dan-koneksi/final-report.md`.

| SHA | Tahap dan tugas | Perubahan | Berkas |
|---|---|---|---|
| 6f3501a2410e95ba648d659b32ed238cac5ff29e | architect design | docs(btfs): tetapkan izin per akar dan tinjauan produksi | 014-btfs-izin-dan-koneksi.md, 0003-izin-koneksi.md |
| bad927e630cd474855ac11b7da33d0848f49455c | develop access | feat(btfs): ikat akses lokal dan persetujuan produksi ke versi akar | access.m, connections.m, copy.m, package.blood, panels.h, panels.m, recovery.c, schema.h, store.c, file_worker.py, file_worker_keychain.m, panels.py |
| 5697140bb582355bb554c9f73e4b14ab68e2253f | develop access | test(btfs): buktikan izin per operasi dan persetujuan lewat panel | BUG-001.md, BUG-002.md, development-report.md, 0003-izin-koneksi.md, connections.py, panels_ui.m |
| eeabc1565d3e4aa3f69ca0f379942482ab6b49bc | develop access | docs(btfs): catat pencapaian dan verifikasi izin | 014-btfs-izin-dan-koneksi.md |
| 733854fb03bddc3f47a45dfab5329ed292b264fc | review access | docs(review): catat alias ganda, sisa uji dan sampel subfolder | review-report.md |
| 1239a69aa1db20a1267cf0dddbe1e0a69b94dee2 | develop access | fix(btfs): tampilkan sisa uji terdahulu per akar | connections.m, panels.m, BUG-003.md, connections.py |
| 58976a16f78d8fa021c44d14b5a1b72f790d168d | develop access | fix(btfs): jaga keunikan alias pada revisi terkini | connections.m, BUG-004.md, connections.py |
| 8d1d88437893e8b33995c7fdf6e7a89738fb9ec5 | develop access | fix(btfs): uji sampel pada subfolder pilihan panel | connections.m, panels.m, BUG-005.md, connections.py |
| b4876456a812a66071df9532d58823ff9dbda09e | develop access | docs(btfs): rekam verifikasi ketiga perbaikan | development-report.md |
| e4d34d38240131f27b8bc62b47f8e12948d716ae | review access | docs(review): terima perbaikan dan catat uji pemisahan operasi | 014-btfs-izin-dan-koneksi.md, review-report.md |
| 1eb003d0411ce4d80d5e48095763d5e0cebbcb6d | test access | docs(test): rekam bukti akses lokal dan dua klon bersih | 014-btfs-izin-dan-koneksi.md, test-report.md |
