# 012 · Kendali dan jadwal

Tiga fitur selesai di inti BTE. [Spesifikasi 0005](../../specs/bte/0005-kendali-dan-jadwal.md), [hasil pengembangan](development-report.md), [review independen](review-report.md) dan [uji akhir](test-report.md) mencakup AC-1 sampai AC-5. Sumber disetujui pada `0a166405500f38c03d06cfc4609ea644e6f27e9d`. Revisi teknis sebelum penyelarasan status adalah `3d20af2d1483d47d6469a1e930cc5ce5d32ce5b2fe040dd71fa76422a4029c4a`.

## Pemakaian oleh host

1. Bentuk [Control](../../../packages/bte/control.blood) dari Plan tetap per tujuan. Simpan perintah dan versi bersama dalam satu transaksi penulis. Periksa hak sebelum menampilkan status. Untuk grup, periksa semua versi anggota aktif sebelum commit dan gabungkan veto sumber untuk revisi yang sama.
2. Gunakan [kebijakan giliran](../../../packages/bte/schedule.blood) sebelum dispatch. Simpan zona, jendela UTC dan nomor kejadian kalender yang sama untuk jam berulang. Setiap giliran keempat memilih tiket tertua yang layak. Hitung slot terpisah dari byte. Debit keempat anggaran per arah sebelum I/O. Hentikan bagian baru saat jendela tutup dan simpan checkpoint.
3. Saat restart pastikan pemilik lama berhenti. Ambil alih dengan generasi lebih tinggi. Periksa hasil nyata sebelum menutup niat. Hanya bukti absen yang sesuai boleh melepas penahanan gangguan. Pertahankan sumber saat batal. Gangguan sementara memakai lima retry otomatis dengan jeda dasar 1 sampai 16 detik dan variasi 0 sampai 999 ms. Simpan tenggat server serta batas host yang dikurangi bersamaan dengan insiden.

## Bukti dan batas

Probe dan SQLite privat membuktikan replay, persaingan dua penulis dan pemulihan file setelah SIGKILL. Durasi luring 72 jam disimulasikan. Review kedua menutup empat temuan mayor. Satu catatan minor tersisa mengenai otomatisasi kasus jam berulang yang diuji manual. Lima investigasi terdokumentasi di [BUG-001](bugs/BUG-001.md), [BUG-002](bugs/BUG-002.md), [BUG-003](bugs/BUG-003.md), [BUG-004](bugs/BUG-004.md) dan [BUG-005](bugs/BUG-005.md).

Host menjamin kebenaran bukti, eksklusivitas dan transaksi grup. Kebijakan aplikasi dan pengujian penuh AT15, AT17 serta TF12 tetap memerlukan integrasi produk. Tidak ada migrasi skema produk atau perubahan dependensi. Untuk rollback, hentikan worker, pertahankan jurnal, veto, bagian dan bukti. Kembalikan paket bersama probe ke versi sebelum 012. Jangan melanjutkan pekerjaan lama tanpa rekonsiliasi.

## Riwayat

Leader Astra 6.3 menulis spesifikasi, kode, uji dan dokumentasi. Subagent Architect Astra xhigh memeriksa integrasi dan Sol high memeriksa silang. Tiga Developer Astra high memverifikasi perubahan. Lima Debugger Sol high menyelidiki penyebab. Dua Reviewer Sol high menilai diff dari eee56eb. Tester Sol medium menjalankan uji akhir. Model diperiksa melalui turn_context Codex.

Repositori bte, cabang main. Pengiriman langsung ke origin/main tanpa PR, merge atau force push. Commit penutup memuat laporan ini, changelog dan penyelarasan status. SHA penutup dapat diperiksa dengan `git log -1 --format=%H -- docs/scope/012-bte-kendali-dan-jadwal/final-report.md`.

| Commit | Perubahan | Tahap dan tugas | Berkas |
|---|---|---|---|
| 85aa58d312e854dc094600c81c3cf3fc3fc24fe1 | docs(bte): tetapkan kendali dan kelayakan giliran per tujuan | architect · design | 012-bte-kendali-dan-jadwal.md, 0005-kendali-dan-jadwal.md |
| a325073576d6e37c794a63381f9f01817b38b7a3 | feat(bte): kendalikan publikasi, giliran dan retry per tujuan | develop · control | apps/probe/control.blood, journal.blood, main.blood, 012-bte-kendali-dan-jadwal.md, BUG-001.md, BUG-002.md, development-report.md, packages/bte/control.blood, control_tests.blood, schedule.blood, control.py |
| 314980b14c5c6a6bba40ecadee7a7cd92c865e6d | docs(review): catat empat temuan pemulihan kendali | review · control | review-report.md |
| 0a166405500f38c03d06cfc4609ea644e6f27e9d | fix(bte): pulihkan transfer aktif dan tahan kerja hingga bukti tersedia | develop · control | apps/probe/control.blood, BUG-003.md, BUG-004.md, BUG-005.md, development-report.md, packages/bte/control.blood, control_tests.blood, control.py |
| ac0f768009aee594cc67a5ca95d6ed578f22c77c | docs(review): tutup empat temuan kendali dan catat uji jam berulang | review · control | 012-bte-kendali-dan-jadwal.md, review-report.md |
| 33253699738b44047357f2d3c4a74edc0c1efe2c | docs(test): rekam hasil kendali dan pemulihan dua klon | test · control | 012-bte-kendali-dan-jadwal.md, test-report.md |
