# Handoff 016

Arsip a8f7bf6 dilepas pada urutan 33. State dan jurnal disalin bersama dan dibandingkan identik sebelum dibuka pada main 9a62e81. Tidak ada penulis aktif, perubahan awal atau isu lama terbuka. Basis bersama 8c5bb5a. Desain tetap dicentang. Penomoran spec dan skema mengikuti 024. Bukti lama tersimpan di Git dan laporan pengembangan. Bukti integrasi harus diulang. Arahan pengguna memisahkan gate lokal dan kualifikasi layanan.

## Pemetaan integrasi

Seluruh commit di bawah dipetakan bersama ke `21cf3670e0ccdc5edcc1094dd8785ba2ac2a1745` pada basis `9a62e8138b6756a6502f88faa8265d8e4664277e`. Diff arsip diterapkan selektif. Versi 4 milik antrean dipertahankan, Site memakai skema 5 dan spec 0005. Pengujian migrasi, indeks serta BUG-005 ikut direkonsiliasi. Tidak ada penulisan ke arsip.

- `ff1d7407136ff82c516358580ee8136cdab466db` docs(bdsm): tetapkan identitas akun dan pemulihan Dropbox
- `44cbd8dd488f0966c302ad60909a02260a919c2e` feat(bdsm): simpan identitas akun dan file Dropbox pada skema 4
- `9146582f23a9ed7399173b34f86ea517f9ad96bf` feat(bdsm): ikat akses Dropbox dan bukti rentang pada akun dan revisi
- `73686ae6613c2b5f2c90367691844edbbdc2f272` test(bdsm): periksa dua akun dan sepuluh pekerjaan lewat loopback
- `a85f15f36e0b924d7f797560c530221c2104ec03` feat(bdsm): tampilkan akun dan pemilih berkas di Site Manager
- `8445e27c440b22743321ae9294f3009520ab1890` fix(bdsm): pisahkan sesi baru dari respons lama saat akses berakhir
- `3264a99f01ff6781d19df32e71ad28ab876fa6c8` test(bdsm): ukur pemulihan Dropbox sintetis dan periksa panel akun
- `64e27e8713fbe5d834cfd5092ca76e0ed8c1ccb4` fix(bdsm): bedakan gangguan metadata dari perubahan revisi
- `91863afcdebe957de31b40c7b19b612c013cdda3` fix(bdsm): putus akses akun saat Dropbox menolak izin refresh
- `a8f7bf635c357f40aef4cf6fdd11e8a321663bb9` docs(scope): catat bukti lokal 016 dan kebutuhan validasi Dropbox resmi
