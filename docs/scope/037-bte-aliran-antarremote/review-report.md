# 037 · Tinjauan independen

## BUG-001 · Perubahan diminta

Astra 6.3 high meninjau empat berkas pada diff 4fede55..0aee3ba dari penulis kode Sol 6.2 high. Pemeriksaan statis menemukan satu masalah mayor pada AC3 di packages/bte/relay.blood baris 48. Saat Held, disconnect mengabaikan putus kedua. Akibatnya resume di baris 130 sampai 149 bisa menerima dua bukti sebelum putus kedua dan mengaktifkan I/O atau menyatakan Sent.

Perbaikannya perlu mengganti epoch setiap kali koneksi putus selama Active atau Held. Pertahankan rentang posisi dan tolak pasangan lama atau campuran. Kedua sisi harus memberi bukti setelah putus terakhir.

## BUG-002 · Cakupan pengujian

Peninjau Astra 6.3 high yang baru memeriksa 4fede55..b7510f5. BUG-001 selesai di relay.blood baris 47 sampai 55 dan 131 sampai 145. Dua uji pada relay_tests.blood baris 161 sampai 200 memeriksa bukti campuran, posisi dan luapan.

Temuan mayor berikutnya menyangkut uji AC1 di relay_tests.blood baris 16 sampai 55. Pengujian melalui preview saja tidak mendeteksi hilangnya pemeriksaan identitas dan izin di open_relay baris 22 sampai 26. Dua temuan minor meminta uji baca nol yang bisa diulang dan persetujuan replan pada Active, Sent serta Fault.

## Persetujuan akhir

Peninjau baru menyetujui diff 4fede55..527ec80 untuk AC1 sampai AC4. Tidak ada temuan tersisa. Pemeriksaan statis meliputi relay.blood baris 47 sampai 55 dan 131 sampai 151 serta relay_tests.blood baris 16 sampai 23, 98 sampai 132 dan 213 sampai 253. BUG-001 dan BUG-002 selesai. git diff --check bersih.

Leader memeriksa metadata thread Codex untuk setiap penulis kode dan ketiga peninjau. Penulis memakai Sol 6.2 high dan peninjau memakai Astra 6.3 high. Uji runtime dilaporkan terpisah.

## Integrasi 462b057..b3fb440

Astra 6.3 high meninjau 11 berkas hasil integrasi oleh Sol 6.2 high. Metadata Codex mengonfirmasi kedua model. Keputusan Approve with nits. Satu temuan minor di indeks baris 181 ditutup dengan tautan spesifikasi, kode dan uji BTE-022. Tautan 042 tetap ada.

Patch inti memiliki git patch-id --stable a2fc4754017899ddb2974da3a1b41d5de4b0d0c7, sama dengan arsip. contract.blood baris 118 sampai 159 mempertahankan staging. relay.blood baris 21 sampai 26 memerlukan pemilihan eksplisit. server_copy.blood baris 14 sampai 23 berdiri sendiri. Tidak ada perubahan aplikasi atau komponen bersama. git diff --check bersih.
