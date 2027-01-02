# 037 · Implementasi aliran

Sol 6.2 high mengerjakan tugas stream pada desain 7a53ad8. Metadata Codex mengonfirmasi model dan tingkat upaya. Leader memeriksa perubahan dan memasukkan kode beserta tujuh uji dalam 0aee3ba.

* AC1. Method.Streaming dipilih eksplisit di preview. Dua koneksi dan kapasitas tujuan tetap diperiksa. Staging tetap memakai margin.
* AC2. Relay.pump mengisi satu blok sampai batas kredit terkecil. Saat 100 penulisan tak maju, jumlah baca tetap satu. Kredit baca nol masih mengizinkan pengosongan blok. Uji terpisah Leader di salinan privat menahan 16.777.216 byte lalu mengirim satu byte terakhir.
* AC3. Putus membuang blok tentatif. Relay.resume mencocokkan identitas, epoch, masa berlaku dan offset kedua bukti. Uji putus baca dan hilang balasan tulis menghasilkan 15 byte masuk, 9 keluar, 8 unik dan isi sama. Relay.replan hanya mengembalikan metode bila disetujui.
* AC4. Sent tidak menerbitkan atau menghapus. Worker mengelola kredit, pemeriksaan hak, bukti adapter dan jurnal selama restart.

python3 tools/check.py bte keluar 0 dengan 60/60 uji dan lint bersih. Pemeriksaan awal verify.py saat penyusunan tes menemukan dua parameter closure tak terpakai di relay_tests.blood. Setelah koreksi, BLOOD_NO_VERDICT_CACHE=1 python3 -Bu tests/macos/verify.py keluar 0 dengan 66/66 uji, penanda restart 101 dan 202 serta dua AX complete.

## Perbaikan BUG-001

Sol 6.2 high mereproduksi dua kegagalan pada versi awal. Di b7510f5, disconnect juga menaikkan epoch saat Held. Kedua pasangan campuran dan bukti dari putus pertama tertolak. Luapan menghentikan aliran. Perintah python3 tools/check.py bte kemudian lulus 62/62 dengan lint bersih.

## Perbaikan BUG-002

Pada 527ec80, Sol 6.2 high menambah pemeriksaan langsung open_relay, penolakan bukti tanpa waktu, pembacaan nol yang dapat dicoba kembali dan pilihan pemulihan dalam empat fase. Hanya pengujian berubah. Perintah python3 tools/check.py bte lulus 64/64 tanpa temuan lint.

## Integrasi pada main 462b057

Sol 6.2 high menerapkan diff kode dari 4fede55..8d0d10e sesudah commit desain b712fea. Leader dan pengembang mencocokkan git hash-object dengan blob arsip untuk packages/bte/contract.blood, relay.blood dan relay_tests.blood. Ketiganya identik. Tidak ada perubahan pada salin server 036 atau host 022. Method.Streaming tetap memerlukan pilihan eksplisit. python3 tools/check.py bte keluar 0 dengan lint bersih dan 66/66 uji termasuk 11 uji relay dan dua uji salin server.
